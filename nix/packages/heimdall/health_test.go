package main

import "testing"

func TestHealthStateHysteresis(t *testing.T) {
	state := healthState{}
	state.observe(true, 2, 3)
	if state.healthy {
		t.Fatal("service became healthy before the rise threshold")
	}
	state.observe(true, 2, 3)
	if !state.healthy {
		t.Fatal("service did not become healthy at the rise threshold")
	}

	state.observe(false, 2, 3)
	state.observe(false, 2, 3)
	if !state.healthy {
		t.Fatal("service became unhealthy before the fall threshold")
	}
	state.observe(false, 2, 3)
	if state.healthy {
		t.Fatal("service remained healthy after the fall threshold")
	}
}

func TestHealthStateSuccessResetsFailureCount(t *testing.T) {
	state := healthState{healthy: true}
	state.observe(false, 1, 2)
	state.observe(true, 1, 2)
	state.observe(false, 1, 2)
	if !state.healthy {
		t.Fatal("a success did not reset the failure count")
	}
	state.observe(false, 1, 2)
	if state.healthy {
		t.Fatal("service remained healthy after consecutive failures")
	}
}
