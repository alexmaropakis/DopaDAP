# PraxisDAP
PracisDAP (Praxis Data Analysis Pipeline) is a MATLAB-based pipeline for synchronization, preprocessing, and analysis of behavioral optogenetic data for lever pressing and licking tasks. 

It is develped by Alex Maropakis, Bernardo Sabatini's Lab, Harvard Medical School.

# Structure
1. Record behavioral data: lever pressing or licking, with optogenetics
2. Preprocess behavioral data: synchronize between acquisition systems using sync pulse, assign a common timestamp to every event
3. Analyze session: extract trial table for each session, align signals, produce basic analysis of aligned signals, and plot session summaries
4. Experimental analysis: pool all sessions across all animals and perform data analysis

# ICSS Lever Pressing Task 
Inputs:
* Laser
* LED
* Lever
* Cameras (2X)

Outputs:
* Laser/LED pulse events
*   Length
*   Time
* Lever pressing events
*   Length
*   Time

# Lateralized Licking Task 
Inputs:
* Laser
* LED
* Left lick
* Right lick
* Cameras (2X)
