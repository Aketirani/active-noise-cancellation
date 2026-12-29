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

## 📦 Installation

For the MATLAB GUI, install [MATLAB](https://www.mathworks.com/help/install/eg/install-mathworks-software.html) and Git. Tested with MATLAB R2025b and Signal Processing Toolbox.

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

The project can be run directly in a web browser or through the MATLAB GUI.

### Interactive Demo

Launch the [Interactive Demo](https://aketirani.github.io/active-noise-cancellation/web/) to simulate filters, optimize parameters and explore noise reduction.

### MATLAB GUI

Open the project in MATLAB Desktop or [MATLAB Online](https://matlab.mathworks.com/open/github/v1?repo=Aketirani/active-noise-cancellation&amp;file=run.m) and execute [run.m](run.m) to launch the GUI.

## 📂 Structure

```text
active-noise-cancellation/
├── .github/                 # GitHub Actions workflows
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
│   ├── utilities/           # Shared functions
│   │   ├── applyfilter.m    # Run a selected filter
│   │   ├── loadconfig.m     # Read configuration files
│   │   ├── plotstyle.m      # Plot appearance
│   │   ├── recorder.m       # Record audio
│   │   └── resulttable.m    # Format and sort results
│   ├── anc.m                # ANC pipeline
│   └── gui.m                # Graphical user interface
├── tests/                   # Quick MATLAB and web validation
├── web/                     # Interactive browser application
├── .gitignore               # Git ignore rules
├── license.md               # Source code license
├── readme.md                # Project documentation
└── run.m                    # Main MATLAB script
```

## ⚙️ Configuration

- [config/config.txt](config/config.txt) — file paths and output filenames.
- [config/parameters.txt](config/parameters.txt) — default parameters shared by MATLAB and the interactive demo, organized into General, Simulate Filters, Optimize Parameters and Noise Reduction.

Both files use the same section-based format: lowercase names, `name = value`, comma-separated numeric lists and `#` comments. Each algorithm has independent filter settings and optimization candidates. The GUI and web controls can override these defaults for an experiment; Reset restores the configured defaults. The bundled audio uses 8 kHz, so only change the sampling rate when using matching audio data.

## 📊 Dataset

<table>
  <thead>
    <tr><th align="left">File</th><th align="left">Description</th></tr>
  </thead>
  <tbody>
    <tr><td><a href="data/speech.mat"><code>data/speech.mat</code></a></td><td>Generated clean speech signal</td></tr>
  </tbody>
  <tbody>
    <tr><td><a href="data/noise.mat"><code>data/noise.mat</code></a></td><td>Seeded Gaussian noise</td></tr>
  </tbody>
  <tbody>
    <tr><td><a href="data/bpir.mat"><code>data/bpir.mat</code></a></td><td>Designed FIR primary path impulse response</td></tr>
  </tbody>
  <tbody>
    <tr><td><a href="data/rec.mat"><code>data/rec.mat</code></a></td><td>Generated example recording</td></tr>
  </tbody>
  <tbody>
    <tr><td><code>data/recording.mat</code></td><td>Personal recording</td></tr>
  </tbody>
</table>

See [Dataset Details](docs/dataset.md) for generation parameters.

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
  <img src="assets/Flowchart.svg" alt="ANC application flowchart" width="600" height="650" />
</p>

## 📈 Results

The included results and plots were generated using the default MATLAB parameters. Each CSV includes the filter parameters used and the corresponding mean squared error (MSE).

<table>
  <thead>
    <tr><th align="left">CSV Results</th><th align="left">Description</th></tr>
  </thead>
  <tbody>
    <tr><td><a href="results/SimulationErrors.csv"><code>results/SimulationErrors.csv</code></a></td><td>Simulation errors and filter parameters</td></tr>
  </tbody>
  <tbody>
    <tr><td><a href="results/OptimalParameters.csv"><code>results/OptimalParameters.csv</code></a></td><td>Parameter combinations and optimal result</td></tr>
  </tbody>
  <tbody>
    <tr><td><a href="results/NoisySpeechErrors.csv"><code>results/NoisySpeechErrors.csv</code></a></td><td>Speech errors, filter parameters and SNR</td></tr>
  </tbody>
</table>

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

The choice of adaptive algorithm depends on the desired outcome and parameter selection. Filtered adaptive algorithms achieve lower error floors but converge more slowly than non-filtered adaptive algorithms.

## 💬 Discussions

Visit [GitHub Discussions](https://github.com/Aketirani/active-noise-cancellation/discussions) to ask questions, share results or suggest improvements.
