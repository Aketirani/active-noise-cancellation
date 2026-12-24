# Mathematical Formulation

The project implements real-valued, single-channel FIR filters for noise estimation and simulated active noise cancellation.

## Notation

| Symbol | Description |
| --- | --- |
| $x(n)$ | Reference signal |
| $d(n)$ | Desired signal |
| $y(n)$ | Controller output or estimated noise |
| $y'(n)$ | Controller output after the secondary path |
| $e(n)$ | Estimation error |
| $L$ | Controller filter length |
| $\mathbf{x}_n$ | Vector of the current and previous $L-1$ reference samples |
| $\mathbf{w}_n$ | Filter coefficients after sample $n$ |
| $\mu$ | Step size |
| $\delta$ | NLMS denominator regularization |
| $\beta$ | RLS forgetting factor |
| $\lambda$ | RLS initialization regularization |
| $P(z)$ | Primary path |
| $S(z)$ | Secondary path |
| $\hat S(z)$ | Estimated secondary path |

## Adaptive Algorithms

The FIR output uses the coefficients from the previous update:

$$
y(n)=\mathbf{w}_{n-1}^{T}\mathbf{x}_n,\qquad
e(n)=d(n)-y(n)
$$

### Wiener Filter

The finite-length Wiener filter minimizes the expected squared error. The implementation estimates the reference autocorrelation matrix $\mathbf{R}_{xx}$ and the desired-reference cross-correlation vector $\mathbf{r}_{dx}$ using biased correlations:

$$
\mathbf{R}_{xx}\mathbf{w}_{opt}=\mathbf{r}_{dx}
$$

The linear system is solved directly, using a pseudoinverse if the correlation matrix is numerically singular. It is an offline benchmark because it uses the complete signal record.

Source: [wiener.m](../src/filters/wiener.m)

### LMS

$$
\mathbf{w}_n=\mathbf{w}_{n-1}+\mu e(n)\mathbf{x}_n
$$

LMS approximates the gradient of the mean squared error using the current sample. Its stability depends on the reference signal power and the step size.

Source: [lms.m](../src/filters/lms.m)

### NLMS

$$
\mathbf{w}_n=\mathbf{w}_{n-1}+
\frac{\mu e(n)}{\delta+\mathbf{x}_n^T\mathbf{x}_n}\mathbf{x}_n
$$

Normalization compensates for changes in reference energy. The regularization $\delta>0$ avoids division by zero. The conventional step-size range is $0<\mu<2$.

Source: [nlms.m](../src/filters/nlms.m)

### RLS

Initialize the inverse correlation matrix as $\mathbf{Q}_0=\lambda^{-1}\mathbf{I}$, with $\mathbf{w}_0=\mathbf{0}$. For each new sample:

$$
\mathbf{k}_n=\frac{\mathbf{Q}_{n-1}\mathbf{x}_n}
{\beta+\mathbf{x}_n^T\mathbf{Q}_{n-1}\mathbf{x}_n}
$$

$$
\mathbf{w}_n=\mathbf{w}_{n-1}+\mathbf{k}_ne(n)
$$

$$
\mathbf{Q}_n=\frac{\mathbf{Q}_{n-1}-
\mathbf{k}_n\mathbf{x}_n^T\mathbf{Q}_{n-1}}{\beta}
$$

Here $\mathbf{Q}_n$ corresponds to `Pn` in the code and is distinct from the primary path $P(z)$. The project uses $0<\beta<1$ and $\lambda>0$. RLS recursively solves an exponentially weighted least-squares problem.

Source: [rls.m](../src/filters/rls.m)

## Filtered Adaptive Algorithms

<p align="center">
  <img src="../assets/FilteredSystem.svg" alt="Filtered adaptive noise cancellation system diagram" width="600" height="350" />
</p>

The actual secondary path filters the controller output; its estimate filters the reference used for adaptation:

$$
y'(n)=(S*y)(n),\quad x'(n)=(\hat S*x)(n),\quad e(n)=d(n)-y'(n)
$$

The asterisk represents convolution. The code subtracts the estimated noise, equivalent to adding an opposite-polarity actuator signal. Let $\mathbf{x}'_n$ be the vector of the current and previous $L-1$ filtered reference samples.

### FxLMS

$$
\mathbf{w}_n=\mathbf{w}_{n-1}+\mu e(n)\mathbf{x}'_n
$$

Source: [fxlms.m](../src/filters/fxlms.m)

### FxNLMS

$$
\mathbf{w}_n=\mathbf{w}_{n-1}+
\frac{\mu e(n)}{\delta+(\mathbf{x}'_n)^T\mathbf{x}'_n}\mathbf{x}'_n
$$

The same conventional normalized step-size range is used, but accurate secondary path estimation is also important for stability.

Source: [fxnlms.m](../src/filters/fxnlms.m)

### FxRLS

Use the filtered reference vector in the RLS gain and inverse correlation update:

$$
\mathbf{k}_n=\frac{\mathbf{Q}_{n-1}\mathbf{x}'_n}
{\beta+(\mathbf{x}'_n)^T\mathbf{Q}_{n-1}\mathbf{x}'_n}
$$

$$
\mathbf{w}_n=\mathbf{w}_{n-1}+\mathbf{k}_ne(n)
$$

$$
\mathbf{Q}_n=\beta^{-1}\mathbf{Q}_{n-1}
-\beta^{-1}\mathbf{k}_n(\mathbf{x}'_n)^T\mathbf{Q}_{n-1}
$$

The conventional filtered-X adaptation uses an approximate filtered regressor when the controller coefficients change over time. Its performance depends on the path estimate and adaptation settings.

Source: [fxrls.m](../src/filters/fxrls.m)

## Experimental Assumptions

- The primary path is the impulse response from `bpir.mat`; the simulated secondary path is $0.9P(z)$. This is a deliberately related path, not an independent acoustic measurement. With exact path models the ideal controller gain is $1/0.9$, so the benchmark does not represent every acoustic environment.
- The secondary path is estimated using separate white-noise training data and LMS. The estimated coefficients are retained, but reference delay states start at zero for each independent experiment.
- Supply actual and estimated secondary path coefficients to the filtered algorithms. Omitted path coefficients default to zero for compatibility and cannot provide effective cancellation.
- The Wiener benchmark and adaptive filters estimate noise directly; filtered algorithms model an additional secondary path. Their performance is specific to the signal, path, filter length and parameter choices, not a universal ranking.
- Optimization averages Monte Carlo errors over all samples. The original implementation uses independent realizations for each candidate; paired realizations can reduce comparison variance. An independent paired-realization check of the default LMS grid selected the same optimum ($L=14$, $\mu=0.07$).
- In noisy speech, $d(n)=s(n)+(P*x)(n)$. Adaptation uses $d(n)-y'(n)$ for the filtered algorithms (or $d(n)-y(n)$ for ordinary filters). Evaluation uses the known noise residual rather than clean speech energy.

## Performance Metrics

The mean squared error (MSE) and its display in decibels are

$$
\mathrm{MSE}=\frac{1}{N}\sum_{n=1}^{N}e(n)^2,\qquad
\mathrm{MSE}_{dB}=10\log_{10}(\mathrm{MSE})
$$

Simulation averages squared errors over experiments and reports the final 100 iterations (or fewer when shorter). Optimization averages across samples and experiments. Noisy-speech results average the squared known-noise residual over the signal.

| Algorithm | Main computational cost |
| --- | --- |
| Wiener | Correlation estimation and an offline matrix solve |
| LMS, NLMS | $O(L)$ per sample |
| RLS | $O(L^2)$ per sample |
| FxLMS, FxNLMS | $O(L+M)$ per sample |
| FxRLS | $O(L^2+M)$ per sample |

Here $M$ is the actual secondary path length; the estimated path uses $L$ coefficients in this implementation.

## Validation

From the repository root in MATLAB:

```matlab
addpath('tests');
validatefilters
```

The test compares Wiener and RLS against independent least-squares solutions, checks identity-path equivalence, exercises delayed and mismatched secondary paths, compares filtered algorithms against independent computations, and checks convergence and invalid inputs. Use `validatefilters(true)` to also compare with MathWorks DSP System Toolbox reference filters. The toolbox is optional for validation and is not required by the application.

## References

- [MathWorks — LMS and NLMS algorithms](https://www.mathworks.com/help/dsp/ref/dsp.lmsfilter-system-object.html)
- [MathWorks — RLS algorithm](https://www.mathworks.com/help/dsp/ref/dsp.rlsfilter-system-object.html)
- [MathWorks — Active Noise Control Using a Filtered-X LMS FIR Adaptive Filter](https://www.mathworks.com/help/audio/ug/active-noise-control-using-a-filtered-x-lms-fir-adaptive-filter.html)
- [Stanford EE264 — Wiener Filtering](https://web.stanford.edu/class/archive/ee/ee264/ee264.1072/mylecture12.pdf)
- [Classical FxRLS formulation, Section 2 — Applied Sciences (2023), 13(4), 2715](https://doi.org/10.3390/app13042715)
- [Normalized filtered-X formulation — Forum Acusticum (2025)](https://dael.euracoustics.org/confs/fa2025/data/articles/000565.pdf)
