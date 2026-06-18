# Pre-processing phase 

# Overview
During the pre-processing phase, PraxisDAP uses the `concatMat()` function to binarize and trim raw recording data from a .mat file.
* Loads .mat file from source directory
* Binarizes each analog channel with a hysteresis/Schmitt trigger-like threshold
* Caps session at max number of trials/presses/licks
* Trims first/last press/lick with 10s padding
* Returns *_processed.mat files for easy downstream analysis

Outputs:
1. raw  = table of trimmed raw analog channels
2. bin  = table of binarized channels (+ Time column)
3. t    = time vector (s), t=0 at trimmed start
4. Fs   = sampling frequency used
