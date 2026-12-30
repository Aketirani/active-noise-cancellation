# Dataset

The bundled signals are newly generated for this project. The speech signal was generated using Sound.

| File | Samples | Generation |
| --- | ---: | --- |
| `speech.mat` | 32,000 | Clean speech, “The quick brown fox jumps over the lazy dog.” |
| `noise.mat` | 32,000 | Seeded Gaussian noise (seed 20261227), zero mean |
| `bpir.mat` | 13 | Hamming-window band-pass FIR, 1180–1620 Hz |

Speech was resampled from 48 kHz to 8 kHz, high-pass filtered at 65 Hz and matched to the original RMS. Noise RMS is 0.200474; the primary path L2 norm is 0.471998. The MATLAB files contain column vectors of double precision values.
