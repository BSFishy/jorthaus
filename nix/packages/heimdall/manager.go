package main

import (
	"errors"
	"fmt"
	"syscall"

	"github.com/vishvananda/netlink"
)

type addressManager interface {
	Set(interfaceName, address string, present bool) error
}

type netlinkAddressManager struct{}

func (netlinkAddressManager) Set(interfaceName, address string, present bool) error {
	link, err := netlink.LinkByName(interfaceName)
	if err != nil {
		return fmt.Errorf("find interface %q: %w", interfaceName, err)
	}
	addr, err := netlink.ParseAddr(address)
	if err != nil {
		return fmt.Errorf("parse address %q: %w", address, err)
	}

	if present {
		err = netlink.AddrAdd(link, addr)
		if errors.Is(err, syscall.EEXIST) {
			return nil
		}
		if err != nil {
			return fmt.Errorf("add %s to %s: %w", address, interfaceName, err)
		}
		return nil
	}

	err = netlink.AddrDel(link, addr)
	if errors.Is(err, syscall.EADDRNOTAVAIL) || errors.Is(err, syscall.ESRCH) {
		return nil
	}
	if err != nil {
		return fmt.Errorf("remove %s from %s: %w", address, interfaceName, err)
	}
	return nil
}
