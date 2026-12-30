<h1 align="center">🔇 Active Noise Cancellation</h1>

<p align="center">
  Exploring active noise cancellation through adaptive filtering, signal simulation and speech enhancement.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/MATLAB-0076A8" alt="MATLAB" />
  <img src="https://img.shields.io/badge/Signal%20Processing-0076A8" alt="Signal Processing" />
  <img src="https://img.shields.io/badge/Adaptive%20Filtering-0076A8" alt="Adaptive Filtering" />
</p>

<p align="center">
  <img src="assets/anc.gif" alt="Active noise cancellation animation" width="400" height="250" />
</p>

<p align="center">
  <a href="https://matlab.mathworks.com/open/github/v1?repo=Aketirani/active-noise-cancellation&amp;file=run.m"><img src="https://www.mathworks.com/images/responsive/global/open-in-matlab-online.svg" alt="MATLAB Online" /></a>
  <a href="https://se.mathworks.com/matlabcentral/fileexchange/185639-active-noise-cancellation-using-filtered-adaptive-algorithms"><img src="https://www.mathworks.com/matlabcentral/images/matlab-file-exchange.svg" alt="View on MATLAB File Exchange" /></a>
</p>

## 🔍 Overview

Active Noise Cancellation (ANC) reduces unwanted noise by generating an opposing signal. This project compares seven filters using simulations and noisy speech:

- **Adaptive:** LMS, NLMS and RLS.
- **Filtered adaptive:** FxLMS, FxNLMS and FxRLS.
- **Benchmark:** Wiener filter.

## 🚀 Execution

### Interactive Demo

Open the [Interactive Demo](https://aketirani.github.io/active-noise-cancellation/web/) to simulate filters, optimize parameters and explore noise reduction.

### MATLAB GUI

Tested with MATLAB R2025b and Signal Processing Toolbox. Git is required to clone and update the repository.

**Clone Repository**

Run in the MATLAB Command Window:

```matlab
!git clone https://github.com/Aketirani/active-noise-cancellation.git
cd active-noise-cancellation
```

Open the project in MATLAB Desktop or [MATLAB Online](https://matlab.mathworks.com/open/github/v1?repo=Aketirani/active-noise-cancellation&amp;file=run.m) and execute [run.m](run.m) to launch the GUI.

**Update Repository**

Close the GUI and run from the project directory:

```matlab
!git switch main
!git pull --ff-only
clear classes
```

## 📂 Structure

```text
active-noise-cancellation/
├── .github/                 # GitHub Actions workflows
├── assets/                  # Images, icons, diagrams and flowchart source
├── config/                  # File paths and default parameters
├── data/                    # MATLAB signal data
├── docs/                    # Mathematical documentation
├── logs/                    # Execution logs (generated at runtime)
├── plots/                   # Generated plots
├── results/                 # Experiment results
├── src/                     # MATLAB source code
│   ├── analysis/            # Simulations, optimization and noise reduction
│   ├── filters/             # Adaptive filters and Wiener filter
│   ├── utilities/           # Shared functions
│   ├── anc.m                # ANC pipeline
│   └── gui.m                # Graphical user interface
├── tests/                   # Quick MATLAB and web validation
├── web/                     # Interactive browser application
├── .gitignore               # Git ignore rules
├── license.md               # Source code license
├── readme.md                # Project documentation
└── run.m                    # Main MATLAB script
```

## 📊 Dataset

See [Dataset Details](docs/dataset.md) for generation parameters.

<table>
  <thead>
    <tr><th>File</th><th>Description</th></tr>
  </thead>
  <tbody>
    <tr><td><a href="data/speech.mat">data/speech.mat</a></td><td>Generated clean speech signal</td></tr>
  </tbody>
  <tbody>
    <tr><td><a href="data/noise.mat">data/noise.mat</a></td><td>Seeded Gaussian noise</td></tr>
  </tbody>
  <tbody>
    <tr><td><a href="data/bpir.mat">data/bpir.mat</a></td><td>Designed FIR primary path impulse response</td></tr>
  </tbody>
</table>

## 🧠 Methodology

See [Mathematical Formulation](docs/algorithms.md) for equations and algorithm details.

### Adaptive Algorithms

<p align="center">
  <img src="assets/AdaptiveSystem.svg" alt="Adaptive noise cancellation system diagram" width="600" height="350" />
</p>

### Filtered Adaptive Algorithms

<p align="center">
  <img src="assets/FilteredSystem.svg" alt="Filtered adaptive noise cancellation system diagram" width="600" height="350" />
</p>

## 🔁 Flowchart

<p align="center">
  <img src="assets/Flowchart.svg" alt="ANC application flowchart" width="600" height="588" />
</p>

## 📈 Results

Results and plots generated using the default MATLAB parameters.

- [results/SimulationErrors.csv](results/SimulationErrors.csv)
- [results/OptimalParameters.csv](results/OptimalParameters.csv)
- [results/NoisySpeechErrors.csv](results/NoisySpeechErrors.csv)

<table>
  <tbody>
    <tr>
      <td align="center" valign="top">
        <strong>Simulation Performance</strong><br />
        <a href="plots/SimulationPerformance.png"><img src="plots/SimulationPerformance.png" alt="Simulation Performance" width="350" /></a>
      </td>
      <td align="center" valign="top">
        <strong>Simulation Convergence</strong><br />
        <a href="plots/SimulationConvergence.png"><img src="plots/SimulationConvergence.png" alt="Simulation Convergence" width="350" /></a>
      </td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td align="center" valign="top">
        <strong>Optimal Parameters</strong><br />
        <a href="plots/OptimalParameters.png"><img src="plots/OptimalParameters.png" alt="Optimal Parameters" width="350" /></a>
      </td>
      <td align="center" valign="top">
        <strong>Noisy Speech Comparisons</strong><br />
        <a href="plots/NoisySpeechComparisons.png"><img src="plots/NoisySpeechComparisons.png" alt="Noisy Speech Comparisons" width="350" /></a>
      </td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td align="center" valign="top">
        <strong>Noisy Speech Performance</strong><br />
        <a href="plots/NoisySpeechPerformance.png"><img src="plots/NoisySpeechPerformance.png" alt="Noisy Speech Performance" width="350" /></a>
      </td>
      <td align="center" valign="top">
        <strong>Noisy Speech Convergence</strong><br />
        <a href="plots/NoisySpeechConvergence.png"><img src="plots/NoisySpeechConvergence.png" alt="Noisy Speech Convergence" width="350" /></a>
      </td>
    </tr>
  </tbody>
</table>

## 💡 Conclusion

Filtered adaptive algorithms generally achieve lower residual errors, while conventional adaptive algorithms tend to converge faster. The choice of algorithm depends on the desired balance between convergence speed and residual error, as well as the selected filter parameters.
