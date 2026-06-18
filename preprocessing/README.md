# Pre-processing phase 

# Overview
During the pre-processing phase, PraxisDAP uses the loadSessions() function to:
1. Load .mat files from source directory 
2. Binarize each analog channel with a hysteresis/Schmitt trigger-like threshold system (extracts relevant signals, defined via opts.)
3. Cap sessions at max number of trials
4. Trim sessions around first/last trial event with 10s padding (optional: set opts.trimFrames = False)
5. Synchronize between Plexon NIDAQ AI data and up to two cameras acquiring data via Bonsai (aligns sync pulses)
7. Return *_processed.mat files for easy downstream analysis 

After recording sessions everyday, select the directories of that day's sessions, enter parameters as needed, and run loadSessions() for all sessions. This completes the time-consuming preprocessing and synchronization process so later, the data can just be analyzed. 
