# Heimdall

Heimdall runs one health command per configured service and manages the service
addresses on a configured interface. An address starts absent, is added after
`rise` consecutive successful checks, and is removed after `fall` consecutive
failed checks. Check commands are executed directly with their configured
arguments; Heimdall does not interpret them through a shell. Executable paths
must be absolute, and check commands run with Heimdall's privileges.

The service addresses must be owned exclusively by Heimdall. They should not
also be configured statically by networkd. On startup, Heimdall removes all
configured addresses before beginning health checks; on shutdown, it removes
them again. The process therefore needs permission to change interface
addresses.

Example configuration:

```json
{
  "interface": "lo",
  "services": [
    {
      "name": "postgres",
      "address": "10.1.11.11/32",
      "command": ["/nix/store/...-postgres-check/bin/postgres-check"],
      "interval": "2s",
      "timeout": "1s",
      "rise": 2,
      "fall": 3
    }
  ]
}
```

Run it with:

```text
heimdall --config /path/to/heimdall.json
```
