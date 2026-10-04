function P = default_params()
%DEFAULT_PARAMS  Parameters shared by all protocols plus protocol settings.
%
%   Network, radio and traffic values follow the EER-RL reference setting
%   (Mutombo et al., Mobile Inf. Syst. 2021, Table 1 and public code) and
%   the EER-DRL setting (Zhou and Wen, IEEE Sensors J. 2026, Table II).
%   Values that neither paper reports are marked "assumed".

% network
P.area      = 100;        % side of the square field [m]
P.bs        = [50 50];    % base-station position [m]
P.E0range   = [1 2];      % initial energy ~ U[1,2] J
P.Rc        = 20;         % communication (neighbourhood) range [m]
P.maxRounds = 5000;       % simulated rounds
P.maxHops   = 50;         % safety cap on hops per packet (never reached:
                          % candidate sets make routes loop-free and short)
P.trafficProb = 1;        % probability of one reading per node per round;
                          % 1 reproduces the original periodic-traffic study

% radio (first-order model)
P.k      = 4000;          % data packet [bit]
P.Lctrl  = 200;           % control packet [bit]            (assumed)
P.Eelec  = 50e-9;         % electronics [J/bit]
P.Eamp   = 100e-12;       % amplifier [J/bit/m^2]
P.EDA    = 5e-9;          % aggregation [J/bit/signal]

% EER-RL (baseline)
P.rl.p        = 0.5;      % energy weight in Q (reported)
P.rl.alpha    = 1;        % learning rate (reported)
P.rl.gamma    = 0.95;     % discount (reported)
P.rl.chRatio  = 0.10;     % CH_tot = ceil(0.1 * alive) (reference code)
P.rl.rotFrac  = 0.4;      % re-cluster when a CH falls to 40% of its
                          % energy at election (reference code)

% EER-DRL (reimplemented)
P.drl.alpha     = 0.1;    % learning rate (reported)
P.drl.gamma     = 0.95;   % discount (reported)
P.drl.eps0      = 0.9;    % epsilon-greedy start (reported)
P.drl.epsEnd    = 0.1;    % epsilon-greedy end (reported)
P.drl.epsRounds = 2000;   % exponential decay horizon (reported)
P.drl.chRatio   = 0.10;   % "10% (adaptive)" (reported); Inf = no cap
                          % (tuned value used in the paper: Inf)
P.drl.rotFrac   = 0.2;    % CH hand-over after spending this fraction of
                          % its election-time energy (not reported: tuned;
                          % the paper uses results/tuned_params.mat: 0.4)
P.drl.voidPen   = -1;     % Q target when next hop is a dead end (assumed)
P.drl.energyNorm = 'initial'; % residual energy relative to own E0 (as reported);
                          % 'mean' = relative to mean E0 (diagnostic only)

% EER-AC (proposed)
P.ac.alphaC   = 0.1;      % critic step size (fast time scale)
P.ac.alphaA   = 0.05;     % actor step size (slow time scale)
P.ac.gamma    = 0.95;     % discount (same as baselines)
P.ac.kappa    = 2;        % energy-scarcity exponent in the hop cost
P.ac.kappaCH  = NaN;      % exponent in the CH cost (NaN = same as kappa)
P.ac.gmax     = 100;      % cap on the scarcity factor eps^-kappa (routing)
P.ac.epsMin   = 0.01;     % floor on normalised residual energy
P.ac.beta0    = 5;        % inverse temperature of the initial policy
P.ac.zeta     = 0.0;      % entropy-regularisation weight
P.ac.thMax    = 10;       % preference clipping (numerical safety)
P.ac.cFail    = 100;      % cost of a failed hop / dead end (normalised)
P.ac.chRatio  = Inf;      % CH cap (Inf = none; tuned)
P.ac.rotFrac  = 0.2;      % CH hand-over threshold (tuned; paper: 0.4 from
                          % results/tuned_params.mat)
P.ac.policy   = 'softmax';% 'softmax' (tabular actor) | 'boltz' (critic-informed
                          % actor: pi ~ exp(betaQ*q + theta)) | 'greedy' (critic only)
P.ac.betaQ    = 5;        % inverse temperature on the critic look-ahead ('boltz')
P.ac.chScore  = 'critic'; % 'critic' (proposed) | 'sc' (EER-DRL score, ablation)
P.ac.learnActor = true;   % false freezes the actor at its initial policy
P.heur.epsEnergy = 0.01;  % residual-energy floor for the nonlearned baseline

% Optional battery-charged status experiment (main published runs: false).
% The model counts payload bits and first-order radio energy, without a MAC.
P.status.charge = false;
P.status.actorBits = 64;   % critic value + residual energy, chosen ACK
P.status.heurBits = 32;    % residual energy, each queried candidate
P.status.startup = true;   % one value broadcast per EER-AC node
P.status.heurMode = 'fresh'; % 'fresh' query or 'periodic' broadcast cache
P.status.beaconPeriod = 10; % rounds between EER-H energy broadcasts

% logging
P.snapRounds = [1 500 1000 1500 2000 2500 3000];  % residual-energy snapshots
end
