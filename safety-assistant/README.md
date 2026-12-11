# Safety guidance assistant

A deliberately limited, cautious knowledge base for college-project evaluation. It is not a substitute for emergency, medical or legal professionals.

On the backend, `GUIDANCE_PROVIDER=local` needs no cloud account. For Dialogflow, create an English agent with intents grounded in `knowledge.json`, set `GUIDANCE_PROVIDER=dialogflow` and `GOOGLE_CLOUD_PROJECT`. For Vertex AI, set `GUIDANCE_PROVIDER=vertex`, `VERTEX_REGION` and an available `VERTEX_MODEL` identifier. Firebase Admin application-default credentials must have only the relevant service permissions. The API falls back to the local reference response if the cloud request fails.

Do not send identifiable incident details or live location to the assistant. Cloud guidance requires independent content review before real-world use.
