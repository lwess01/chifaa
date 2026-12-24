const crypto = require('crypto');
const { faker } = require('@faker-js/faker');

const chance = (p) => faker.number.int({ min: 1, max: 1000 }) <= p * 1000;

// Date -> 'AAAA-MM-JJ'
const day = (d) => d.toISOString().slice(0, 10);

const between = (from, to) =>
  from >= to ? from : faker.date.between({ from, to });

function key() {
  const k = process.env.DATA_KEY;
  if (!k || k.length !== 64) {
    throw new Error('DATA_KEY manquante ou invalide dans database/.env');
  }
  return Buffer.from(k, 'hex');
}

function encrypt(text) {
  const iv = crypto.randomBytes(12);
  const cipher = crypto.createCipheriv('aes-256-gcm', key(), iv);
  const enc = Buffer.concat([cipher.update(text, 'utf8'), cipher.final()]);
  return Buffer.concat([iv, cipher.getAuthTag(), enc]);
}

function hmac(text) {
  return crypto.createHmac('sha256', key()).update(text).digest('hex');
}

module.exports = { chance, day, between, encrypt, hmac };