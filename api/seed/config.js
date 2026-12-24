module.exports = {
  SEED: 2026,
  START: new Date('2025-12-01T00:00:00Z'),
  REF_NOW: new Date('2026-12-01T00:00:00Z'),
  COUNTS: { users: 200, kbItems: 50, organisations: 30, messages: 500 },

  GOVERNORATES: [
    'TN-11','TN-12','TN-13','TN-14','TN-21','TN-22','TN-23','TN-31',
    'TN-32','TN-33','TN-34','TN-41','TN-42','TN-43','TN-51','TN-52',
    'TN-53','TN-61','TN-71','TN-72','TN-73','TN-81','TN-82','TN-83',
  ],

  AGE_BANDS: [
    { weight: 15, value: '18-29' }, { weight: 25, value: '30-39' },
    { weight: 30, value: '40-49' }, { weight: 20, value: '50-59' },
    { weight: 10, value: '60+' },
  ],
  LANGUAGES: [
    { weight: 40, value: 'Darija' }, { weight: 30, value: 'French' },
    { weight: 20, value: 'MSA' },    { weight: 10, value: 'Mixed' },
  ],
  CHANNELS: [
    { weight: 80, value: 'App' },      { weight: 10, value: 'Web' },
    { weight: 7,  value: 'WhatsApp' }, { weight: 3,  value: 'Voice' },
  ],
    
  CANCER_TYPES: [
    { weight: 90, value: 'Breast' }, { weight: 7, value: 'Prefer not to say' },
    { weight: 3, value: 'Other' },
  ],
  FACILITIES: [
    { weight: 55, value: 'Public hospital' }, { weight: 35, value: 'Private clinic' },
    { weight: 5, value: 'Abroad' }, { weight: 5, value: 'Prefer not to say' },
  ],

  TREATMENTS: ['Surgery', 'Reconstruction', 'Chemotherapy', 'Radiotherapy',
        'Hormone therapy', 'Targeted therapy', 'Immunotherapy'],

  CARE_PHASES: ['Suspicion', 'Diagnosis', 'Surgery', 'Chemo or radiotherapy',
     'Hormone therapy', 'Follow-up', 'Remission'],
  
  SIDE_EFFECTS: ['Fatigue', 'Nausea', 'Hair loss', 'Pain', 'Neuropathy',
    'Hot flashes', 'Lymphedema', 'Sleep problems', 'Anxiety',
 'Skin reactions', 'Appetite loss'],
};