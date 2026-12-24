const bcrypt = require('bcryptjs');
const { faker } = require('@faker-js/faker');
const { COUNTS, GOVERNORATES, AGE_BANDS, LANGUAGES, CHANNELS, START, REF_NOW } =
  require('./config');
const { chance, day, between, encrypt, hmac } = require('./util');

module.exports = async function comptes(client, ctx) {
  const password = process.env.SEED_STAFF_PASSWORD;
  if (!password) throw new Error('SEED_STAFF_PASSWORD manquant dans database/.env');
  const hash = bcrypt.hashSync(password, 10);

  const staff = [
    ['DS-01', 'steward@chifaa.test',  'Data steward'],
    ['CR-01', 'clinicien@chifaa.test', 'Clinical reviewer'],
    ['SR-01', 'securite@chifaa.test', 'Safety reviewer'],
    ['CT-01', 'contenu@chifaa.test',  'Content team'],
    ['AD-01', 'admin@chifaa.test',    'Admin'],
  ];
  for (const [id, login, role] of staff) {
    await client.query(
      'INSERT INTO staff (staff_id, login, password_hash, role) VALUES ($1,$2,$3,$4)',
      [id, login, hash, role]
    );
  }
  ctx.staff = staff.map(([id, , role]) => ({ id, role }));


  ctx.users = [];

  for (let i = 0; i < COUNTS.users; i++) {
    const userPid = faker.string.uuid();
    const registered = between(START, REF_NOW);
    const lastActive = between(registered, REF_NOW);

    await client.query(
      `INSERT INTO users (user_pid, age_band, governorate, preferred_language,
                          access_channel, age_confirmed_18plus,
                          registration_date, last_active_date)
       VALUES ($1,$2,$3,$4,$5,TRUE,$6,$7)`,
      [
        userPid,
        faker.helpers.weightedArrayElement(AGE_BANDS),
        faker.helpers.arrayElement(GOVERNORATES),
        faker.helpers.weightedArrayElement(LANGUAGES),
        faker.helpers.weightedArrayElement(CHANNELS),
        day(registered),
        day(lastActive),
      ]
    );

    const phone = `+21600${String(100000 + i)}`;
    await client.query(
      `INSERT INTO identities (identity_record_id, user_pid, phone_number_enc,
                               phone_hash, display_name_enc)
       VALUES ($1,$2,$3,$4,$5)`,
      [
        faker.string.uuid(), userPid, encrypt(phone), hmac(phone),
        encrypt(faker.person.firstName('female')),
      ]
    );

    // Consentements : un par finalite, avec historique
    const addConsent = async (purpose, givenAt, withdrawnAt) => {
      const status = withdrawnAt ? 'Withdrawn' : 'Given';
      const { rows } = await client.query(
        `INSERT INTO consents (user_pid, consent_purpose, consent_version,
                               consent_status, given_at, withdrawn_at, capture_method)
         VALUES ($1,$2,'v1.0',$3,$4,$5,'In-app') RETURNING consent_id`,
        [userPid, purpose, status, givenAt.toISOString(),
         withdrawnAt ? withdrawnAt.toISOString() : null]
      );
      return { consentId: rows[0].consent_id, status };
    };

    const user = { userPid, registered, lastActive };
    user.consentService = await addConsent('Service use', registered, null);

    if (chance(0.7)) {                       // 70 % donnent le consentement sante
      const given = new Date(registered.getTime() + 60000);
      const withdrawn = chance(0.1) ? between(given, REF_NOW) : null;
      user.consentHealth = await addConsent('Health data', given, withdrawn);
    }
    if (chance(0.3)) {                       // 30 % donnent le consentement enquete
      const given = new Date(registered.getTime() + 120000);
      user.consentSurvey = await addConsent('Survey', given, null);
    }
    ctx.users.push(user);
  }

  console.log(`  comptes : ${staff.length} membres du personnel, ${ctx.users.length} utilisatrices`);
};