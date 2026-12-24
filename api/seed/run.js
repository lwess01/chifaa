const pool = require('../../database/db');
const { faker } = require('@faker-js/faker');
const { SEED } = require('./config');

const steps = [
  require('./01_comptes'),
  require('./02_sante'),
];

(async () => {
  faker.seed(SEED);
  const client = await pool.connect();
  try {
    const { rows } = await client.query('SELECT count(*)::int AS n FROM users');
    if (rows[0].n > 0) {
      throw new Error('La base contient deja des donnees : lance "npm run db:fresh".');
    }
    await client.query('BEGIN');
    const ctx = {};
    for (const step of steps) await step(client, ctx);
    await client.query('COMMIT');
    console.log('Seed termine.');
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    console.error('Erreur détaillée :', err.stack || err);
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
})();