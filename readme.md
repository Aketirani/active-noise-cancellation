<h1 align="center">🔇 Active Noise Cancellation Using Filtered Adaptive Algorithms</h1>

<p align="center">
  MATLAB project for active noise cancellation, adaptive filtering and digital signal processing (DSP), comparing seven filters on simulated signals and noisy speech.
</p>

<p align="center">
  <strong>MATLAB · Signal Processing · Adaptive Filtering</strong>
</p>

<p align="center">
  <img src="assets/anc.gif" alt="Active noise cancellation animation" width="400" height="250" />
</p>

<p align="center">
  <a href="https://aketirani.github.io/active-noise-cancellation/web/"><img src="https://img.shields.io/badge/Interactive%20Demo-2763C5" alt="Try Interactive Demo" /></a>
  <a href="https://matlab.mathworks.com/open/github/v1?repo=Aketirani/active-noise-cancellation&amp;file=run.m"><img src="https://www.mathworks.com/images/responsive/global/open-in-matlab-online.svg" alt="Open in MATLAB Online" /></a>
  <a href="https://se.mathworks.com/matlabcentral/fileexchange/185639-active-noise-cancellation-using-filtered-adaptive-algorithms"><img src="https://www.mathworks.com/matlabcentral/images/matlab-file-exchange.svg" alt="View on MATLAB File Exchange" /></a>
</p>

## 🔍 Overview

Active Noise Cancellation (ANC) reduces unwanted noise by generating an opposing signal. This project compares seven filters using simulations and noisy speech:

- **Adaptive:** LMS, NLMS and RLS.
- **Filtered adaptive:** FxLMS, FxNLMS and FxRLS.
- **Benchmark:** Wiener filter.

## 🌐 Interactive Demo

Open the [Interactive Demo](https://aketirani.github.io/active-noise-cancellation/web/) to explore the seven noise cancellation algorithms directly in your browser without installing MATLAB.

<table>
  <thead>
    <tr><th align="left">Mode</th><th align="left">Description</th></tr>
  </thead>
  <tbody>
    <tr><td>Simulate Filters</td><td>Compare algorithm performance and convergence across simulated experiments</td></tr>
    <tr><td>Optimize Parameters</td><td>Find the filter length and step size that minimize mean squared error (MSE)</td></tr>
    <tr><td>Noise Reduction</td><td>Apply filters to noisy speech and compare audio signals, performance and spectrograms</td></tr>
  </tbody>
</table>

Select a mode and adjust the experiment parameters:

- **Simulate Filters:** Set the iterations, experiments and filter length, then click **Run Simulation**.
- **Optimize Parameters:** Select an algorithm, configure the parameter combinations and click **Run Optimization**.
- **Noise Reduction:** Select a speech sample and algorithm, adjust the noise intensity and filter parameters, and listen to the clean speech, noise only, noisy speech and filtered speech.

Use the algorithm comparison tables and plots to evaluate the results. Higher signal-to-noise ratio (SNR) and noise reduction indicate better noise suppression, while lower MSE indicates lower residual error. Convergence plots show how the error develops over time.

The demo uses the project's bundled signals and browser implementations of the MATLAB algorithms.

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

The `!` prefix executes Git commands in MATLAB. If local plots or results block the pull, save them with `!git stash push -- plots/ results/` before retrying.

## 🚀 Execution

### MATLAB GUI

Open [run.m](run.m) in MATLAB and press **Run** to launch the GUI.

### Execution Modes

<table>
  <thead>
    <tr><th align="left">Mode</th><th align="left">Description</th></tr>
  </thead>
  <tbody>
    <tr><td>Record Audio</td><td>Record speech using a microphone</td></tr>
  </tbody>
  <tbody>
    <tr><td>Simulate Filters</td><td>Compare filter performance</td></tr>
  </tbody>
  <tbody>
    <tr><td>Optimize Parameters</td><td>Find optimal filter parameters</td></tr>
  </tbody>
  <tbody>
    <tr><td>Noise Reduction</td><td>Reduce noise in speech or recorded audio</td></tr>
  </tbody>
</table>

Select the desired modes and click **Run** to start or **Stop** to cancel.

### Project Resources

<table>
  <thead>
    <tr><th align="left">Resource</th><th align="left">Description</th></tr>
  </thead>
  <tbody>
    <tr><td>Data</td><td>View dataset descriptions</td></tr>
  </tbody>
  <tbody>
    <tr><td>Parameters</td><td>View and modify parameters</td></tr>
  </tbody>
  <tbody>
    <tr><td>Results</td><td>View experiment results</td></tr>
  </tbody>
  <tbody>
    <tr><td>Plots</td><td>View generated plots</td></tr>
  </tbody>
</table>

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
├── web/                     # Interactive browser application
├── .gitattributes           # Git file attributes
├── .gitignore               # Git ignore rules
├── license.md               # Source code license
├── readme.md                # Project documentation
└── run.m                    # Main MATLAB script
```

## 📊 Dataset

<table>
  <thead>
    <tr><th align="left">File</th><th align="left">Description</th></tr>
  </thead>
  <tbody>
    <tr><td><a href="data/speech.mat"><code>data/speech.mat</code></a></td><td>AI-generated clean speech signal</td></tr>
  </tbody>
  <tbody>
    <tr><td><a href="data/noise.mat"><code>data/noise.mat</code></a></td><td>Noise signal</td></tr>
  </tbody>
  <tbody>
    <tr><td><a href="data/bpir.mat"><code>data/bpir.mat</code></a></td><td>Primary path impulse response</td></tr>
  </tbody>
  <tbody>
    <tr><td><a href="data/rec.mat"><code>data/rec.mat</code></a></td><td>AI-generated example recording</td></tr>
  </tbody>
  <tbody>
    <tr><td><code>data/recording.mat</code></td><td>Personal recording, generated locally and ignored by Git</td></tr>
  </tbody>
</table>

The bundled signals use an 8 kHz sampling rate. The speech and example recording are generated voices, the noise is seeded Gaussian noise, and the primary path is a designed FIR filter.

See [Dataset Details](docs/dataset.md) for generation parameters and benchmark comparisons.

**Audio examples:** [Clean speech](data/previews/speech.wav) · [Noisy speech](data/previews/noisy_speech.wav) · [Filtered speech](data/previews/filtered_speech.wav) · [Example recording](data/previews/rec.wav) · [Noise](data/previews/noise.wav) · [Primary path](data/previews/bpir.wav)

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

The MATLAB results below use the regenerated dataset. See [Dataset Benchmark](docs/dataset.md#benchmark) for the before-and-after comparison.

<table>
  <thead>
    <tr><th align="left">CSV Results</th><th align="left">Description</th></tr>
  </thead>
  <tbody>
    <tr><td><a href="results/SimulationErrors.csv"><code>results/SimulationErrors.csv</code></a></td><td>Filter errors for simulated signals</td></tr>
  </tbody>
  <tbody>
    <tr><td><a href="results/NoisySpeechErrors.csv"><code>results/NoisySpeechErrors.csv</code></a></td><td>Filter errors for noisy speech</td></tr>
  </tbody>
  <tbody>
    <tr><td><a href="results/OptimalParameters.csv"><code>results/OptimalParameters.csv</code></a></td><td>Optimized filter parameters</td></tr>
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
        <strong>Noisy Speech Comparisons</strong><br />
        <a href="plots/NoisySpeechComparisons.png"><img src="plots/NoisySpeechComparisons.png" alt="Noisy Speech Comparisons" width="350" /></a>
      </td>
      <td align="center" valign="top">
        <strong>Noisy Speech Performance</strong><br />
        <a href="plots/NoisySpeechPerformance.png"><img src="plots/NoisySpeechPerformance.png" alt="Noisy Speech Performance" width="350" /></a>
      </td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td align="center" valign="top">
        <strong>Noisy Speech Convergence</strong><br />
        <a href="plots/NoisySpeechConvergence.png"><img src="plots/NoisySpeechConvergence.png" alt="Noisy Speech Convergence" width="350" /></a>
      </td>
      <td align="center" valign="top">
        <strong>Optimal Parameters</strong><br />
        <a href="plots/OptimalParameters.png"><img src="plots/OptimalParameters.png" alt="Optimal Parameters" width="350" /></a>
      </td>
    </tr>
  </tbody>
</table>

## 💡 Conclusion

FxNLMS achieves the lowest simulation error, while FxRLS delivers the best noise reduction on speech. The optimal LMS filter length is 14 with a step size of 0.07.

## 💬 Discussions

Visit [GitHub Discussions](https://github.com/Aketirani/active-noise-cancellation/discussions) to ask questions, share results or suggest improvements.

## 📄 License

The original MATLAB source code is available under the [BSD 3-Clause License](license.md). Data, audio previews, images and other non-code assets are not covered by this license unless explicitly stated; third-party material remains subject to its own terms.
