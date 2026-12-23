<h1 align="center">🔇 Active Noise Cancellation Using Filtered Adaptive Algorithms</h1>

<p align="center">
  Implementation and comparison of adaptive noise cancellation algorithms using MATLAB, evaluated on simulated signals and noisy speech.
</p>

<p align="center">
  <strong>MATLAB · Signal Processing · Adaptive Filtering</strong>
</p>

<p align="center">
  <img src="images/anc.gif" alt="Active noise cancellation animation" width="450" />
</p>

## 📖 Table of Contents

- [Project Overview](#-project-overview)
- [Installation](#-installation)
- [Execution](#-execution)
- [Structure](#-structure)
- [Dataset](#-dataset)
- [Configuration](#-configuration)
- [Methodology](#-methodology)
- [Flowchart](#-flowchart)
- [Results](#-results)
- [Conclusion](#-conclusion)

## 🔍 Project Overview

Active Noise Cancellation (ANC) uses adaptive signal processing to reduce unwanted noise by generating an opposing signal. This project explores the implementation and evaluation of ANC systems in MATLAB using simulated signals and noisy speech.

- Adaptive algorithms: LMS, NLMS and RLS.
- Filtered adaptive algorithms: FxLMS, FxNLMS and FxRLS.
- Wiener filter as a benchmark.
- Simulation, parameter optimization and noisy speech analysis.
- Graphical user interface for running experiments and recording audio.

## 📦 Installation

Install MATLAB by following the [MATLAB installation guide](https://www.mathworks.com/help/install/eg/install-mathworks-software.html).

Clone the repository and navigate to the project directory:

```bash
git clone https://github.com/Aketirani/active-noise-cancellation.git
cd active-noise-cancellation
```

## 🚀 Execution

Open [run.m](run.m) in MATLAB with the project root as the current folder and press **Run** to launch the graphical user interface.

Select the desired operation:

- Record audio
- Simulate adaptive filters
- Optimize parameters
- Perform noise reduction

## 📂 Structure

```text
active-noise-cancellation/
├── config/                  # Configuration
├── data/                    # MATLAB signal data
├── images/                  # Images, GIFs and diagrams
├── logs/                    # Execution logs
├── plots/                   # Generated plots
├── results/                 # Experiment results
├── src/                     # MATLAB source code
│   ├── analysis/            # Simulations, optimization and noise reduction
│   ├── filters/             # Adaptive filters and Wiener filter
│   ├── utilities/           # Supporting functions
│   ├── anc.m                # ANC pipeline
│   └── gui.m                # Graphical user interface
├── .gitattributes
├── .gitignore
├── flowchart.wsd            # Pipeline flowchart source
├── readme.md                # Project documentation
└── run.m                    # Main MATLAB script
```

## 📊 Dataset

| File | Description |
| --- | --- |
| `data/speech.mat` | Speech signal |
| `data/noise.mat` | Noise signal |
| `data/bpir.mat` | Primary path impulse response |
| `data/rec.mat` | Recorded audio, which can be updated by the user |

The noise reference `x(n)` should be uncorrelated with the speech signal, otherwise the adaptive algorithms may inadvertently remove portions of the speech. The speech signal contributes to the desired response `d(n)`; the primary path impulse response `P(z)` is derived from `bpir.mat`.

## ⚙️ Configuration

File paths and output names are defined in [config/config.txt](config/config.txt).

The algorithm parameters can be modified in [src/anc.m](src/anc.m):

| Parameter | Description | Default |
| --- | --- | --- |
| `d` | Recording duration | `4` |
| `p` | Play recorded audio | `0` |
| `T` | Number of iterations | `2000` |
| `N` | Number of experiments | `200` |
| `L` | Filter length | `10` |
| `L_vec` | Filter length vector | `[10, 12, 14, 16]` |
| `mu_vec` | Step size vector | `[0.01, 0.03, 0.05, 0.07, 0.09]` |
| `alg` | Algorithm type | `'LMS'` |
| `play` | Audio to play | `'none'` |
| `src` | Speech signal | `s.speech` |

## 🧠 Methodology

### Adaptive Algorithms

<p align="center">
  <img src="images/AdaptiveSystem.png" alt="Adaptive noise cancellation system diagram" />
</p>

The concept of an adaptive system is illustrated above, which comprises an adjustable filter that takes a reference signal input `x(n)` and generates an anti-noise filter output `y(n)`. The objective is to minimize the estimated error `e(n)`, which signifies the difference between the desired response signal `d(n)` and the generated `y(n)`. Once the difference is calculated, the algorithm adapts the filter coefficients based on the difference. In this context, `P(z)` and `W(z)` represent the impulse response of the primary path and the estimated filter weights, respectively.

### Filtered Adaptive Algorithms

<p align="center">
  <img src="images/FilteredSystem.png" alt="Filtered adaptive noise cancellation system diagram" />
</p>

The above diagram depicts the impulse response filter of the secondary path, denoted by `S(z)`, and its estimated filter, `ˆS(z)`, which compensates for secondary path effects. The impulse response filter of the secondary path can be estimated by inputting a sequence of training data. In order to obtain `S(z)`, the system needs to be tested offline before implementing ANC. One way to achieve this is by utilizing the LMS algorithm and feeding white noise as input to the system. The estimated filter, `ˆS(z)`, is the inverse of the impulse response filter, obtained by transforming the impulse response of the secondary path into the frequency domain, taking its inverse, and then bringing it back into the time domain. Subsequently, the algorithm processes a filtered reference signal input, denoted as `x′(n)`, and computes the estimated error, `e(n)`, which is the difference between the desired response signal, `d(n)`, and the anti-noise filtered output, `y′(n)`.

## 🔁 Flowchart

<p align="center">
  <img src="images/Flowchart.svg" alt="ANC pipeline flowchart" />
</p>

## 📈 Results

The following plots are from the existing experiments included in the repository.

### Simulation

<p align="center">
  <img src="plots/SimulationPerformance.png" alt="Simulated adaptive filter performance comparison" />
</p>

[Convergence plot](plots/SimulationConvergence.png) · [Simulation errors](results/SimulationErrors.csv) · [Optimal parameters](results/OptimalParameters.csv)

### Noisy Speech

<p align="center">
  <img src="plots/NoisySpeechPerformance.png" alt="Noisy speech filter performance comparison" />
</p>

[Signal comparisons](plots/NoisySpeechComparisons.png) · [Convergence plot](plots/NoisySpeechConvergence.png) · [Noisy speech errors](results/NoisySpeechErrors.csv)

## 💡 Conclusion

Obtaining the most feasible result of the adaptive algorithms is contingent upon identifying the optimal parameter values, which can prove challenging, considering the multitude of variables that must be considered. The selection of the appropriate algorithm hinges on the desired outcome. While filtered adaptive algorithms demonstrate improved error floor performance, their convergence speed is slower when compared to non-filtered adaptive algorithms.
