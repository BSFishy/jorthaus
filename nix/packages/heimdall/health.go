package main

type healthState struct {
	healthy   bool
	successes int
	failures  int
}

func (state *healthState) observe(success bool, rise, fall int) {
	if success {
		state.failures = 0
		if state.healthy {
			return
		}
		state.successes++
		if state.successes >= rise {
			state.healthy = true
			state.successes = 0
		}
		return
	}

	state.successes = 0
	if !state.healthy {
		return
	}
	state.failures++
	if state.failures >= fall {
		state.healthy = false
		state.failures = 0
	}
}
