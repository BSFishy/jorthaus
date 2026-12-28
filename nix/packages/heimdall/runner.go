package main

import (
	"context"
	"errors"
	"io"
	"log/slog"
	"os/exec"
	"sync"
	"time"
)

func run(ctx context.Context, cfg config, manager addressManager) error {
	if err := removeServiceAddresses(cfg, manager); err != nil {
		return err
	}

	var workers sync.WaitGroup
	for _, spec := range cfg.Services {
		service := spec.runtime()
		workers.Add(1)
		go func() {
			defer workers.Done()
			runService(ctx, cfg.Interface, service, manager)
		}()
	}
	workers.Wait()

	return removeServiceAddresses(cfg, manager)
}

func removeServiceAddresses(cfg config, manager addressManager) error {
	var cleanupErrors []error
	for _, spec := range cfg.Services {
		service := spec.runtime()
		if err := manager.Set(cfg.Interface, service.address, false); err != nil {
			cleanupErrors = append(cleanupErrors, err)
		}
	}
	return errors.Join(cleanupErrors...)
}

func runService(ctx context.Context, interfaceName string, service service, manager addressManager) {
	state := healthState{}
	addressPresent := false

	for {
		checkCtx, cancel := context.WithTimeout(ctx, service.timeout)
		err := runCheck(checkCtx, service.Command)
		cancel()

		state.observe(err == nil, service.Rise, service.Fall)
		if err != nil {
			slog.Warn("service check failed", "service", service.Name, "error", err)
		}

		if state.healthy != addressPresent {
			if err := manager.Set(interfaceName, service.address, state.healthy); err != nil {
				slog.Error("update service address", "service", service.Name, "address", service.address, "present", state.healthy, "error", err)
			} else {
				addressPresent = state.healthy
				slog.Info("service address state changed", "service", service.Name, "address", service.address, "present", addressPresent)
			}
		}

		timer := time.NewTimer(service.interval)
		select {
		case <-ctx.Done():
			timer.Stop()
			return
		case <-timer.C:
		}
	}
}

func runCheck(ctx context.Context, command []string) error {
	cmd := exec.CommandContext(ctx, command[0], command[1:]...)
	cmd.Stdout = io.Discard
	cmd.Stderr = io.Discard
	if err := cmd.Run(); err != nil {
		return err
	}
	return nil
}
