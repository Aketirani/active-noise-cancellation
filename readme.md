<h1 align="center">🔇 Active Noise Cancellation Using Filtered Adaptive Algorithms</h1>

<p align="center">
  Implementation and comparison of adaptive noise cancellation algorithms using MATLAB, evaluated on simulated signals and noisy speech.
</p>

<p align="center">
  <strong>MATLAB · Signal Processing · Adaptive Filtering</strong>
</p>

<p align="center">
  <img src="assets/anc.gif" alt="Active noise cancellation animation" width="400" height="250" />
</p>

## 📖 Table of Contents

- [Overview](#-overview)
- [Installation](#-installation)
- [Execution](#-execution)
- [Structure](#-structure)
- [Dataset](#-dataset)
- [Configuration](#%EF%B8%8F-configuration)
- [Methodology](#-methodology)
- [Flowchart](#-flowchart)
- [Results](#-results)
- [Conclusion](#-conclusion)

## 🔍 Overview

Active Noise Cancellation (ANC) uses adaptive signal processing to reduce unwanted noise by generating an opposing signal. This project implements and evaluates ANC algorithms in MATLAB using simulated signals and noisy speech.

- Adaptive algorithms: LMS, NLMS and RLS.
- Filtered adaptive algorithms: FxLMS, FxNLMS and FxRLS.
- Offline Wiener filter as a benchmark.
- Simulation, parameter optimization and noisy speech analysis.
- Graphical user interface for running experiments and recording audio.

## 📦 Installation

Install MATLAB by following the [MATLAB installation guide](https://www.mathworks.com/help/install/eg/install-mathworks-software.html).

Tested with MATLAB R2025b and Signal Processing Toolbox. Git must be available to clone and update the repository.

Run the following commands in the MATLAB Command Window. The `!` prefix executes Git commands from MATLAB.

### Clone Repository

1. Set the MATLAB current folder to where you want to store the project.
2. Clone the repository:

   ```matlab
   !git clone https://github.com/Aketirani/active-noise-cancellation.git
   ```

3. Navigate to the project directory:

   ```matlab
   cd active-noise-cancellation
   ```

4. Switch to the main branch:

   ```matlab
   !git switch main
   ```

### Update Repository

1. Close the GUI if open and set the MATLAB current folder to the `active-noise-cancellation` directory.
2. Switch to the main branch and pull the latest changes:

   ```matlab
   !git switch main
   !git pull --ff-only
   ```

3. Clear loaded classes and check the current commit:

   ```matlab
   clear classes
   !git log -1 --oneline
   ```

If Git reports conflicting local changes, use `!git status` to review them before updating.

## 🚀 Execution

Set the MATLAB current folder to the repository root, open [run.m](run.m) and press **Run** to launch the graphical user interface.

### Execution Modes

Select one or more modes. Selected modes are highlighted.

- **Record Audio** — record speech from a microphone.
- **Simulate Filters** — compare adaptive filter performance.
- **Optimize Parameters** — evaluate filter lengths and, where applicable, step sizes.
- **Noise Reduction** — reduce noise in speech or recorded audio.

Click **Run** to start a new execution and **Stop** to cancel at the next safe point. The execution log, elapsed time and progress bar track progress. Use the trash icon to clear the displayed log.

Recording requires a microphone. Click **Record Audio** to check device availability. When recording and noise reduction are selected together, the new recording is used instead of the bundled speech. Signals are trimmed to the shorter length when necessary.

### Project Resources

- **Data** — view dataset descriptions.
- **Parameters** — view and edit execution parameters.
- **Results** — view experiment results.
- **Plots** — view saved plots.
- **About** — view project information from the menu.

Resources open within the same application window. Select **Back** to return to the execution screen without losing selections or log output. Plots are saved in the background without opening separate figure windows.

In **Parameters**, review the descriptions and current values, then select **Apply** to validate and use the settings for subsequent runs. **Restore Defaults** resets the form; select **Apply** to confirm. Unapplied changes are discarded when returning to the execution screen. Parameters are logged with each run and retained in the GUI session without modifying configuration files. Identical settings and selected modes use the same random seed. Results and plots display their file modification times. Optimization reports the best candidate without automatically changing the active settings.

## 📂 Structure

```text
active-noise-cancellation/
├── assets/                  # Images, icons, diagrams and flowchart source
├── config/                  # Configuration
├── data/                    # MATLAB signal data
├── docs/                    # Mathematical documentation
├── logs/                    # Execution logs (generated at runtime)
├── plots/                   # Generated plots
├── results/                 # Experiment results
├── src/                     # MATLAB source code
│   ├── analysis/            # Simulations, optimization and noise reduction
│   ├── filters/             # Adaptive filters and Wiener filter
│   ├── utilities/           # Supporting functions
│   ├── anc.m                # ANC pipeline
│   └── gui.m                # Graphical user interface
├── tests/                   # Independent filter validation
├── .gitattributes           # Git file attributes
├── .gitignore               # Git ignore rules
├── readme.md                # Project documentation
└── run.m                    # Main MATLAB script
```

## 📊 Dataset

| File | Description |
| --- | --- |
| `data/speech.mat` | Speech signal |
| `data/noise.mat` | Noise signal |
| `data/bpir.mat` | Primary path impulse response |
| `data/rec.mat` | Bundled example recording |
| `data/recording.mat` | Personal recording, generated locally and ignored by Git |

The noise reference `x(n)` should be uncorrelated with the speech signal, otherwise the adaptive algorithms may inadvertently remove portions of the speech. The speech signal contributes to the desired response `d(n)`; the primary path impulse response `P(z)` is derived from `bpir.mat`.

## ⚙️ Configuration

File paths, output names and the audio sample rate (8000 Hz) are defined in [config/config.txt](config/config.txt).

Execution parameters can be modified directly in the GUI. Defaults and validation are defined in [src/utilities/parameters.m](src/utilities/parameters.m):

| Parameter | Description | Default |
| --- | --- | --- |
| `d` | Recording duration (seconds) | `4` |
| `p` | Play recorded audio | `0` |
| `T` | Number of iterations | `2000` |
| `N` | Number of experiments | `200` |
| `L` | Filter length | `10` |
| `L_vec` | Filter length vector | `[10, 12, 14, 16]` |
| `mu_vec` | Step size vector | `[0.01, 0.03, 0.05, 0.07, 0.1]` |
| `alg` | Optimization algorithm | `'LMS'` |
| `play` | Audio to play | `'none'` |

## 🧠 Methodology

See [Mathematical Formulation](docs/algorithms.md) for the equations, assumptions and validation of all seven filters.

To run the independent filter validation from the repository root in MATLAB:

```matlab
addpath('tests');
validatefilters
```

### Adaptive Algorithms

<p align="center">
  <img src="assets/AdaptiveSystem.svg" alt="Adaptive noise cancellation system diagram" width="600" height="350" />
</p>

The adaptive filter takes the reference signal `x(n)` and generates an output `y(n)`. Its coefficients are adjusted to minimize the error `e(n) = d(n) - y(n)`, where `d(n)` is the desired response. `P(z)` represents the primary path impulse response and `W(z)` represents the estimated filter weights.

### Filtered Adaptive Algorithms

<p align="center">
  <img src="assets/FilteredSystem.svg" alt="Filtered adaptive noise cancellation system diagram" width="600" height="350" />
</p>

The diagram shows the secondary path `S(z)` and its estimate, which accounts for secondary path effects during adaptation. In these experiments, `S(z) = 0.9P(z)` is a simulated path, estimated offline using LMS and white-noise training data. Results depend on the modeled paths and selected parameters.

The filtered reference signal `x′(n)` is used in the adaptation process, and the estimated error `e(n)` is calculated from the desired response `d(n)` and filtered output `y′(n)`.

Simulation performance averages all experiments; the reported simulation errors use the final 100 iterations (or fewer if the run is shorter). The convergence plot shows the final experiment.

## 🔁 Flowchart

<p align="center">
  <img src="assets/Flowchart.svg" alt="ANC pipeline flowchart" width="600" height="850" />
</p>

## 📈 Results

### Simulation

<p align="center">
  <img src="plots/SimulationPerformance.png" alt="Simulated adaptive filter performance comparison" width="750" height="450" />
</p>

### Noisy Speech

<p align="center">
  <img src="plots/NoisySpeechComparisons.png" alt="Noisy speech and noise-reduced signal comparisons" width="750" height="600" />
</p>

## 💡 Conclusion

The choice of adaptive algorithm depends on the desired outcome and parameter selection. Filtered adaptive algorithms achieve lower error floors but converge more slowly than non-filtered adaptive algorithms.
