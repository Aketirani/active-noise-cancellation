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

## 🔍 Overview

Active Noise Cancellation (ANC) reduces unwanted noise by generating an opposing signal. This project compares seven filters using simulations and noisy speech:

- **Adaptive:** LMS, NLMS and RLS.
- **Filtered adaptive:** FxLMS, FxNLMS and FxRLS.
- **Benchmark:** Wiener filter (offline).

## 📦 Installation

Install [MATLAB](https://www.mathworks.com/help/install/eg/install-mathworks-software.html) and Git. Tested with MATLAB R2025b and Signal Processing Toolbox.

### Clone Repository

In MATLAB, navigate to the desired parent folder and run:

```matlab
!git clone https://github.com/Aketirani/active-noise-cancellation.git
cd active-noise-cancellation
!git switch main
```

### Update Repository

Close the GUI and run from the project directory:

```matlab
!git switch main
!git pull --ff-only
clear classes
```

The `!` prefix executes Git commands in MATLAB.

## 🚀 Execution

Open [run.m](run.m) from the project directory in MATLAB and press **Run**.

### Execution Modes

- **Record Audio** — record speech using a microphone.
- **Simulate Filters** — compare filter performance.
- **Optimize Parameters** — evaluate filter lengths and applicable step sizes.
- **Noise Reduction** — reduce noise in speech or recorded audio.

Select one or more modes, click **Run** to start and **Stop** to cancel. If recording and noise reduction are selected together, the new recording is used instead of the bundled speech.

### Project Resources

- **Data** — dataset descriptions.
- **Parameters** — view and edit settings.
- **Results** — experiment results.
- **Plots** — saved plots.

Resources open within the GUI. Select **Apply** to use edited parameters or **Restore Defaults** and **Apply** to reset them.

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

The noise reference should be uncorrelated with the speech signal.

## ⚙️ Configuration

Edit execution parameters directly in the GUI or review the defaults in [parameters.m](src/utilities/parameters.m). File paths, output names and the 8000 Hz sample rate are defined in [config.txt](config/config.txt).

## 🧠 Methodology

See [Mathematical Formulation](docs/algorithms.md) for equations, experimental assumptions and filter validation.

### Adaptive Algorithms

<p align="center">
  <img src="assets/AdaptiveSystem.svg" alt="Adaptive noise cancellation system diagram" width="600" height="350" />
</p>

The filter adapts its coefficients to minimize the error between the desired signal and its estimated noise output.

### Filtered Adaptive Algorithms

<p align="center">
  <img src="assets/FilteredSystem.svg" alt="Filtered adaptive noise cancellation system diagram" width="600" height="350" />
</p>

Filtered-X algorithms account for the secondary path during adaptation. In this project, the simulated secondary path is estimated using LMS.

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
