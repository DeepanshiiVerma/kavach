const {createHash} = require('node:crypto');
const { admin, enabled } = require('./store');
const knowledge = require('../../safety-assistant/knowledge.json');

function localGuide(query) {
  const q = query.toLowerCase().replace(/[^a-z0-9\s]/g, ' ');
  const normalized = ' ' + q.replace(/\s+/g, ' ').trim() + ' ';
  const entry = knowledge.find(item => item.keywords.some(word => normalized.includes(' ' + word + ' '))) || knowledge.at(-1);
  return {answer: entry.answer, provider: 'local', disclaimer: 'Informational only; not an emergency service or professional advice.'};
}

async function guidance(query, uid) {
  const fallback = localGuide(query);
  const provider = process.env.GUIDANCE_PROVIDER;
  const project = process.env.GOOGLE_CLOUD_PROJECT;
  if (!enabled || !project || !['dialogflow','vertex'].includes(provider)) return fallback;
  try {
    const token = (await admin.app().options.credential.getAccessToken()).access_token;
    const headers = {'Content-Type':'application/json', Authorization:'Bearer ' + token};
    const session = createHash('sha256').update(uid).digest('hex').slice(0, 32);
    let url, body;
    if (provider === 'dialogflow') {
      url = 'https://dialogflow.googleapis.com/v2/projects/' + project + '/agent/sessions/' + session + ':detectIntent';
      body = {queryInput: {text: {text: query, languageCode: 'en'}}};
    } else {
      const region = process.env.VERTEX_REGION || 'us-central1';
      const model = process.env.VERTEX_MODEL;
      if (!model) return fallback;
      url = 'https://' + region + '-aiplatform.googleapis.com/v1/projects/' + project +
        '/locations/' + region + '/publishers/google/models/' + model + ':generateContent';
      body = {systemInstruction: {parts:[{text: 'Provide only cautious, non-diagnostic commuter safety information. Use the supplied reference response; do not invent laws, emergency numbers, or medical instructions. Direct immediate danger to local emergency services.'}]},
        contents: [{role:'user', parts:[{text:'Reference: ' + fallback.answer + '\nQuestion: ' + query}]}]};
    }
    const response = await fetch(url, {method:'POST', headers, body: JSON.stringify(body),
      signal: AbortSignal.timeout(12000)});
    if (!response.ok) return fallback;
    const result = await response.json();
    const answer = provider === 'dialogflow' ? result.queryResult?.fulfillmentText :
      result.candidates?.[0]?.content?.parts?.map(part => part.text).join(' ');
    return answer ? {...fallback, answer, provider} : fallback;
  } catch {
    return fallback;
  }
}

module.exports = {guidance, localGuide};
