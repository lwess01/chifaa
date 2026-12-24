const pool = require('./db');

(async () => {
  try {
    const res = await pool.query(
      'SELECT count(*) AS nb FROM information_schema.tables WHERE table_schema = $1 AND table_type = $2',
      ['public', 'BASE TABLE']
    );
    console.log('Connexion OK. Nombre de tables :', res.rows[0].nb);
  } catch (err) {
    console.error('Erreur :', err.message);
  } finally {
    await pool.end();
  }
})();