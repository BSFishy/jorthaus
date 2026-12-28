package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"os"
	"path/filepath"
	"strings"
	"time"
)

type config struct {
	Interface string        `json:"interface"`
	Services  []serviceSpec `json:"services"`
}

type serviceSpec struct {
	Name     string   `json:"name"`
	Address  string   `json:"address"`
	Command  []string `json:"command"`
	Interval string   `json:"interval"`
	Timeout  string   `json:"timeout"`
	Rise     int      `json:"rise"`
	Fall     int      `json:"fall"`
}

type service struct {
	serviceSpec
	interval time.Duration
	timeout  time.Duration
	address  string
}

func loadConfig(path string) (config, error) {
	file, err := os.Open(path)
	if err != nil {
		return config{}, fmt.Errorf("open %q: %w", path, err)
	}
	defer file.Close()

	decoder := json.NewDecoder(file)
	decoder.DisallowUnknownFields()

	var cfg config
	if err := decoder.Decode(&cfg); err != nil {
		return config{}, fmt.Errorf("decode JSON: %w", err)
	}
	if err := decoder.Decode(new(any)); !errors.Is(err, io.EOF) {
		if err == nil {
			return config{}, errors.New("configuration contains multiple JSON values")
		}
		return config{}, fmt.Errorf("read trailing JSON: %w", err)
	}

	if err := cfg.validate(); err != nil {
		return config{}, err
	}
	return cfg, nil
}

func (cfg config) validate() error {
	if strings.TrimSpace(cfg.Interface) == "" {
		return errors.New("interface must not be empty")
	}
	if len(cfg.Services) == 0 {
		return errors.New("services must not be empty")
	}

	seenNames := make(map[string]struct{}, len(cfg.Services))
	seenIPs := make(map[string]string, len(cfg.Services))
	for i, spec := range cfg.Services {
		prefix := fmt.Sprintf("services[%d]", i)
		if strings.TrimSpace(spec.Name) == "" {
			return fmt.Errorf("%s: name must not be empty", prefix)
		}
		if _, ok := seenNames[spec.Name]; ok {
			return fmt.Errorf("%s: duplicate service name %q", prefix, spec.Name)
		}
		seenNames[spec.Name] = struct{}{}

		if len(spec.Command) == 0 || strings.TrimSpace(spec.Command[0]) == "" {
			return fmt.Errorf("%s: command must contain an executable", prefix)
		}
		if !filepath.IsAbs(spec.Command[0]) {
			return fmt.Errorf("%s: command executable must be an absolute path", prefix)
		}
		if strings.TrimSpace(spec.Address) == "" {
			return fmt.Errorf("%s: address must not be empty", prefix)
		}
		ip, network, err := net.ParseCIDR(spec.Address)
		if err != nil {
			return fmt.Errorf("%s: parse address %q: %w", prefix, spec.Address, err)
		}
		canonicalIP := ip.String()
		if previous, ok := seenIPs[canonicalIP]; ok {
			return fmt.Errorf("%s: IP %s is already managed by service %q", prefix, canonicalIP, previous)
		}
		seenIPs[canonicalIP] = spec.Name
		prefixSize, _ := network.Mask.Size()
		if ip.To4() != nil && prefixSize != 32 {
			return fmt.Errorf("%s: IPv4 service addresses must use a /32 prefix", prefix)
		}
		if ip.To4() == nil && prefixSize != 128 {
			return fmt.Errorf("%s: IPv6 service addresses must use a /128 prefix", prefix)
		}

		interval, err := time.ParseDuration(spec.Interval)
		if err != nil {
			return fmt.Errorf("%s: invalid interval: %w", prefix, err)
		}
		if interval <= 0 {
			return fmt.Errorf("%s: interval must be positive", prefix)
		}
		timeout, err := time.ParseDuration(spec.Timeout)
		if err != nil {
			return fmt.Errorf("%s: invalid timeout: %w", prefix, err)
		}
		if timeout <= 0 {
			return fmt.Errorf("%s: timeout must be positive", prefix)
		}
		if spec.Rise < 1 || spec.Fall < 1 {
			return fmt.Errorf("%s: rise and fall must be at least 1", prefix)
		}
	}
	return nil
}

func (spec serviceSpec) runtime() service {
	interval, _ := time.ParseDuration(spec.Interval)
	timeout, _ := time.ParseDuration(spec.Timeout)
	ip, network, _ := net.ParseCIDR(spec.Address)
	network.IP = ip
	return service{
		serviceSpec: spec,
		interval:    interval,
		timeout:     timeout,
		address:     network.String(),
	}
}
