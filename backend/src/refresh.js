require('dotenv').config();
const { list } = require('./store');
const { requestModel } = require('./routes');
async function refresh() {
  const token = process.env.MODEL_REFRESH_TOKEN;
  if (!token) throw Error('Configure MODEL_REFRESH_TOKEN');
  const reports = (await list('communityReports')).filter(report => report.approved)
    .map(({lat,lng,category}) => ({lat,lng,category}));
  const result = await requestModel('/refresh', {reports}, {Authorization:'Bearer ' + token});
  console.log('Refreshed spatial model:', result);
}
refresh().catch(error => { console.error(error.message); process.exitCode = 1; });
