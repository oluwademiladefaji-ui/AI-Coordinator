const express = require('express');
const { Pool } = require('pg');
const dotenv = require('dotenv');

dotenv.config();

const app = express();
const port = process.env.PORT || 3000;

if (!process.env.DATABASE_URL) {
  console.error('Missing DATABASE_URL in environment');
  process.exit(1);
}

const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  ssl: process.env.NODE_ENV === 'production' ? { rejectUnauthorized: false } : false,
});

app.use(express.urlencoded({ extended: false }));
app.use(express.json());

app.post('/webhook/whatsapp', async (req, res) => {
  const rawFrom = req.body.From || req.body.from || '';
  const fromPhone = String(rawFrom).replace(/^whatsapp:/i, '');
  const body = req.body.Body || req.body.body || '';

  console.log('Incoming WhatsApp webhook');
  console.log('  from:', fromPhone);
  console.log('  body:', body);

  try {
    let teamId = process.env.DEFAULT_TEAM_ID || null;
    let memberId = null;

    if (fromPhone) {
      const memberResult = await pool.query(
        'SELECT id, team_id FROM members WHERE whatsapp_number = $1 LIMIT 1',
        [fromPhone]
      );

      if (memberResult.rows.length > 0) {
        memberId = memberResult.rows[0].id;
        teamId = memberResult.rows[0].team_id;
      }
    }

    if (!teamId) {
      console.warn('No team_id found for incoming message. Set DEFAULT_TEAM_ID or add a member with this whatsapp_number.');
      return res.status(400).send('Missing team configuration');
    }

    await pool.query(
      `INSERT INTO messages (team_id, member_id, direction, body, task_id, interpreted_status, interpreted_confidence)
       VALUES ($1, $2, $3, $4, $5, $6, $7)`,
      [teamId, memberId, 'inbound', body, null, null, null]
    );

    res.type('text/xml').send('<Response></Response>');
  } catch (error) {
    console.error('Error saving incoming WhatsApp message:', error);
    res.status(500).send('Internal server error');
  }
});

app.listen(port, () => {
  console.log(`Bot server listening on port ${port}`);
});
