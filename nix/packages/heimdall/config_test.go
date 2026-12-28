package main

import (
	"strings"
	"testing"
)

func validConfig() config {
	return config{
		Interface: "lo",
		Services: []serviceSpec{
			{
				Name:     "postgres",
				Address:  "10.1.11.11/32",
				Command:  []string{"/nix/store/check-postgres"},
				Interval: "2s",
				Timeout:  "1s",
				Rise:     2,
				Fall:     3,
			},
		},
	}
}

func TestConfigValidate(t *testing.T) {
	if err := validConfig().validate(); err != nil {
		t.Fatalf("valid config rejected: %v", err)
	}
}

func TestConfigValidateRejectsDuplicateAddress(t *testing.T) {
	cfg := validConfig()
	second := cfg.Services[0]
	second.Name = "another-service"
	cfg.Services = append(cfg.Services, second)

	if err := cfg.validate(); err == nil || !strings.Contains(err.Error(), "already managed") {
		t.Fatalf("expected duplicate address error, got %v", err)
	}
}

func TestConfigValidateRequiresHostPrefix(t *testing.T) {
	cfg := validConfig()
	cfg.Services[0].Address = "10.1.11.11/24"

	if err := cfg.validate(); err == nil || !strings.Contains(err.Error(), "/32") {
		t.Fatalf("expected host-prefix error, got %v", err)
	}
}

func TestConfigValidateRequiresCommand(t *testing.T) {
	cfg := validConfig()
	cfg.Services[0].Command = nil

	if err := cfg.validate(); err == nil || !strings.Contains(err.Error(), "command") {
		t.Fatalf("expected command error, got %v", err)
	}
}

func TestConfigValidateRequiresAbsoluteCommand(t *testing.T) {
	cfg := validConfig()
	cfg.Services[0].Command[0] = "check-postgres"

	if err := cfg.validate(); err == nil || !strings.Contains(err.Error(), "absolute path") {
		t.Fatalf("expected absolute-path error, got %v", err)
	}
}

func TestServiceRuntimeCanonicalizesAddress(t *testing.T) {
	spec := validConfig().Services[0]
	spec.Address = "10.1.11.11/32"
	if got := spec.runtime().address; got != "10.1.11.11/32" {
		t.Fatalf("runtime address = %q, want %q", got, "10.1.11.11/32")
	}
}
