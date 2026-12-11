// server.js - the application tier: a small REST API built with Express.
require('dotenv').config();
const path = require('path');
const express = require('express');
const pool = require('./db');

const app = express();
const PORT = Number(process.env.PORT) || 3000;
const HOST = process.env.HOST || '0.0.0.0';

app.use(express.json({ limit: '10kb' })); // parse JSON bodies (small limit)

// ---------- helpers ----------

// Convert a DB row (completed = 0/1) into a clean JSON object.
const toTask = (row) => ({
  id: row.id,
  title: row.title,
  completed: Boolean(row.completed),
  created_at: row.created_at,
});

// Validate the :id URL parameter. Returns a number or null.
const parseId = (value) => {
  const id = Number(value);
  return Number.isInteger(id) && id > 0 ? id : null;
};

// Wrap async handlers so thrown errors reach the error middleware.
const wrap = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);

// ---------- routes ----------

// Health check: also confirms the database is reachable.
app.get('/api/health', async (req, res) => {
  try {
    await pool.query('SELECT 1');
    res.json({ status: 'ok', database: 'connected' });
  } catch (err) {
    console.error('Health check failed:', err.code || err.message);
    res.status(503).json({ status: 'error', database: 'unreachable' });
  }
});

// Release marker used by the zero-downtime deployment test (v1 -> v2).
const APP_RELEASE = require('./package.json').version;
app.get('/api/version', (req, res) => {
  res.json({ version: `v${APP_RELEASE.split('.')[0]}`, release: APP_RELEASE });
});

// List all tasks, newest first.
app.get('/api/tasks', wrap(async (req, res) => {
  const [rows] = await pool.query('SELECT * FROM tasks ORDER BY created_at DESC, id DESC');
  res.json(rows.map(toTask));
}));

// Create a task. Body: { "title": "Buy milk" }
app.post('/api/tasks', wrap(async (req, res) => {
  const title = typeof req.body.title === 'string' ? req.body.title.trim() : '';
  if (!title) return res.status(400).json({ error: 'title is required' });
  if (title.length > 255) return res.status(400).json({ error: 'title must be 255 characters or fewer' });

  // "?" placeholders = parameterized query (prevents SQL injection).
  const [result] = await pool.query('INSERT INTO tasks (title) VALUES (?)', [title]);
  const [rows] = await pool.query('SELECT * FROM tasks WHERE id = ?', [result.insertId]);
  res.status(201).json(toTask(rows[0]));
}));

// Update a task. Body: { "completed": true } and/or { "title": "New" }
app.patch('/api/tasks/:id', wrap(async (req, res) => {
  const id = parseId(req.params.id);
  if (!id) return res.status(400).json({ error: 'invalid task id' });

  const fields = [];
  const values = [];

  if (req.body.completed !== undefined) {
    if (typeof req.body.completed !== 'boolean') {
      return res.status(400).json({ error: 'completed must be true or false' });
    }
    fields.push('completed = ?');
    values.push(req.body.completed ? 1 : 0);
  }
  if (req.body.title !== undefined) {
    const title = typeof req.body.title === 'string' ? req.body.title.trim() : '';
    if (!title || title.length > 255) {
      return res.status(400).json({ error: 'title must be 1-255 characters' });
    }
    fields.push('title = ?');
    values.push(title);
  }
  if (fields.length === 0) return res.status(400).json({ error: 'nothing to update' });

  // Column names above are hard-coded; only values come from the user.
  const [result] = await pool.query(
    `UPDATE tasks SET ${fields.join(', ')} WHERE id = ?`,
    [...values, id]
  );
  if (result.affectedRows === 0) return res.status(404).json({ error: 'task not found' });

  const [rows] = await pool.query('SELECT * FROM tasks WHERE id = ?', [id]);
  res.json(toTask(rows[0]));
}));

// Delete a task.
app.delete('/api/tasks/:id', wrap(async (req, res) => {
  const id = parseId(req.params.id);
  if (!id) return res.status(400).json({ error: 'invalid task id' });

  const [result] = await pool.query('DELETE FROM tasks WHERE id = ?', [id]);
  if (result.affectedRows === 0) return res.status(404).json({ error: 'task not found' });
  res.status(204).end();
}));

// Unknown /api route.
app.use('/api', (req, res) => res.status(404).json({ error: 'route not found' }));

// Optional: serve the frontend (local dev). In production Nginx does this.
if (process.env.SERVE_FRONTEND === 'true') {
  app.use(express.static(path.join(__dirname, '..', 'frontend')));
}

// ---------- error handling ----------

// Catch-all error handler (bad JSON, DB errors, bugs). Never leaks internals.
// eslint-disable-next-line no-unused-vars
app.use((err, req, res, next) => {
  if (err.type === 'entity.parse.failed') return res.status(400).json({ error: 'invalid JSON body' });
  if (err.type === 'entity.too.large') return res.status(413).json({ error: 'request body too large' });
  console.error(err);
  res.status(500).json({ error: 'internal server error' });
});

app.listen(PORT, HOST, () => console.log(`API listening on http://${HOST}:${PORT}`));
