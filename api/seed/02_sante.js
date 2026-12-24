const { faker } = require('@faker-js/faker');
const { REF_NOW, CANCER_TYPES, FACILITIES, TREATMENTS, CARE_PHASES, SIDE_EFFECTS } =
  require('./config');
const { chance, day, between } = require('./util');

module.exports = async function sante(client, ctx) {

  const { rows } = await client.query('SELECT user_pid, age_band FROM users');
  const ageBand = new Map(rows.map((r) => [r.user_pid, r.age_band]));

  const refYear = REF_NOW.getUTCFullYear();
  const bandOf = (y) => {
    const d = refYear - y;
    return d < 1 ? '<1 yr' : d <= 2 ? '1-2 yrs' : d <= 5 ? '3-5 yrs' : '>5 yrs';
  };
  const skip = () => chance(0.1);         

  let profiles = 0, treatmentRows = 0, checkins = 0, effects = 0;

  for (const u of ctx.users) {
    
    if (!u.consentHealth || !chance(0.85)) continue;

    const young = ['18-29', '30-39'].includes(ageBand.get(u.userPid));
    const year = skip() ? null : faker.number.int({ min: 2014, max: refYear });

    await client.query(
      `INSERT INTO health_profiles
         (user_pid, cancer_type, care_phase, diagnosis_period_band, diagnosis_year,
          facility_type, fertility_info_interest, health_consent_version, updated_at)
       VALUES ($1,$2,$3,$4,$5,$6,$7,'v1.0',$8)`,
      [
        u.userPid,
        faker.helpers.weightedArrayElement(CANCER_TYPES),
        skip() ? null : faker.helpers.arrayElement(CARE_PHASES),
        year === null ? null : bandOf(year),
        year,
        faker.helpers.weightedArrayElement(FACILITIES),
        skip() ? null : chance(young ? 0.5 : 0.1),
        between(u.registered, REF_NOW).toISOString(),
      ]
    );
    profiles++;
    u.hasProfile = true;

    const treatments = chance(0.05)
      ? ['Prefer not to say']
      : faker.helpers.arrayElements(TREATMENTS, { min: 1, max: 4 });
    for (const t of treatments) {
      await client.query(
        'INSERT INTO health_profile_treatments (user_pid, treatment_type) VALUES ($1,$2)',
        [u.userPid, t]
      );
      treatmentRows++;
    }

    const nb = faker.number.int({ min: 0, max: 6 });
    for (let k = 0; k < nb; k++) {
      const checkinId = faker.string.uuid();
      await client.query(
        'INSERT INTO health_checkins (checkin_id, user_pid, checkin_date) VALUES ($1,$2,$3)',
        [checkinId, u.userPid, day(between(u.registered, u.lastActive))]
      );
      checkins++;
      for (const e of faker.helpers.arrayElements(SIDE_EFFECTS, { min: 0, max: 4 })) {
        await client.query(
          'INSERT INTO checkin_side_effects (checkin_id, side_effect) VALUES ($1,$2)',
          [checkinId, e]
        );
        effects++;
      }
    }
  }

  console.log(`  sante : ${profiles} profils, ${treatmentRows} traitements, ` +
        `${checkins} bilans, ${effects} effets secondaires`);
};