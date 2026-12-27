# Dataset

The bundled signals are newly generated for this project. The speech files are AI-generated using Sound, not recordings of human speakers or samples from an external speech corpus.

| File | Samples | Generation |
| --- | ---: | --- |
| `speech.mat` | 32,000 | Female voice, “The quick brown fox jumps over the lazy dog.” |
| `rec.mat` | 32,000 | Male voice, “This is a test of the noise cancellation system.” |
| `noise.mat` | 32,000 | Seeded Gaussian noise (seed 20261227), zero mean |
| `bpir.mat` | 13 | Hamming-window band-pass FIR, 1180–1620 Hz |

Speech and example recording were resampled from 48 kHz to 8 kHz, high-pass filtered at 65 Hz and matched to the original RMS. Noise RMS is 0.200474; the primary path L2 norm is 0.471998. The MATLAB files contain column vectors of double precision values. The WAV previews are for listening, with listening gain applied where necessary; the noisy and filtered previews use identical gain. The primary path preview is padded for playback.
