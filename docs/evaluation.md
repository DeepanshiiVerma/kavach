# Evaluation and reproducibility

The project presentation describes 2,500 synthesized urban micro-zones and simulated / field-collected Bengaluru corridors, and reports 67.1% mean spatial risk reduction, +3.8 minutes travel-time overhead and 164 ms average scoring latency. It also reports shake recall/specificity of 96.0%/98.7%, wake-word recognition of 91.7%, detection of all tested >350 m deviations and a 1.85 s model refresh.

Those are presentation-reported figures, not independently reproduced by this repository. The original benchmark inputs and raw device-trial logs are not supplied here. Do not claim that the current implementation achieves these figures.

The Python fixture generator creates a deterministic grid of 2,500 **synthetic** zones near Bengaluru. Tests check K=4, ordering, sampling, fastest-vs-safest behavior and report effects. For a fresh evaluation, collect candidate route polylines, log travel time/risk/sampling coverage and API latency, and compute the mean reduction and travel-time difference across held-out corridors. Validate sensor recall, specificity, false triggers and background behavior with consent on physical devices; keep all data anonymized. Never treat synthetic risk as actual crime or safety evidence.
