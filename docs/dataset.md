# Dataset

The bundled signals are newly generated for this project. The speech files are AI-generated using Sound, not recordings of human speakers or samples from an external speech corpus.

| File | Samples | Generation |
| --- | ---: | --- |
| `speech.mat` | 32,000 | Female voice, “The quick brown fox jumps over the lazy dog.” |
| `rec.mat` | 32,000 | Male voice, “This is a test of the noise cancellation system.” |
| `noise.mat` | 32,000 | Seeded Gaussian noise (seed 20261227), zero mean |
| `bpir.mat` | 13 | Hamming-window band-pass FIR, 1180–1620 Hz |

Speech and example recording were resampled from 48 kHz to 8 kHz, high-pass filtered at 65 Hz and matched to the original RMS. Noise RMS is 0.200474; the primary path L2 norm is 0.471998. The MATLAB files contain column vectors of double precision values. The WAV previews are for listening, with listening gain applied where necessary; the noisy and filtered previews use identical gain. The primary path preview is padded for playback.

## Benchmark

The MATLAB simulation, parameter optimization and noisy-speech reduction were executed with the regenerated dataset using the existing filter parameters. The noisy-speech input SNR was −6.19 dB for the original data and −6.12 dB for the regenerated data.

- [Noisy speech comparison](../results/benchmark/NoisySpeechComparison.csv): residual noise MSE over all samples.
- [Simulation comparison](../results/benchmark/SimulationComparison.csv): average MSE over the final 100 iterations, 200 trials of 2,000 samples.

All seven algorithms recorded lower errors in both experiments than the previous saved MATLAB results. FxRLS had the lowest noisy-speech residual MSE (0.0000128384), a 72.4% reduction from the previous result. FxNLMS had the lowest simulation MSE (0.0000145271). The optimal LMS parameters remained unchanged (filter length 14, step size 0.07).

The comparisons use the archived and current MATLAB outputs; the random trials may differ between runs. The WAV previews were created separately using the Python implementation of the same filter equations.
