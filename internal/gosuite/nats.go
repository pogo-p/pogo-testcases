package gosuite

import (
	"context"
	"fmt"
	"os/exec"
	"path"
	"path/filepath"
	"strings"
	"time"
)

const natsPort = "42229"

// NATS says that the program talks to a NATS server.
func (pr Program) NATS() bool {
	return strings.HasPrefix(pr.ID, services) && strings.HasPrefix(path.Base(pr.ID), "nats-")
}

// Feed starts a NATS server and the publisher, and gives the server's URL and what stops both.
func Feed(ctx context.Context, root, dir, server string) (url string, stop func(), err error) {
	url = "nats://127.0.0.1:" + natsPort
	ctx, cancel := context.WithCancel(ctx)
	nats := exec.CommandContext(ctx, server, "-a", "127.0.0.1", "-p", natsPort) //nolint:gosec // the user's server
	if err := nats.Start(); err != nil {
		cancel()
		return "", nil, fmt.Errorf("the services nats-* need a NATS server (-nats <path>): %w", err)
	}
	bin := filepath.Join(dir, feeder)
	build := exec.CommandContext(ctx, "go", "build", "-o", bin, ".") //nolint:gosec // our own service
	build.Dir = filepath.Join(root, filepath.FromSlash(services), feeder)
	out, err := build.CombinedOutput()
	if err != nil {
		cancel()
		_ = nats.Wait()
		return "", nil, fmt.Errorf("%w: %s", err, out)
	}
	pub := exec.CommandContext(ctx, bin) //nolint:gosec // built above
	pub.Env = append(pub.Environ(), "NATS_URL="+url)
	if err := pub.Start(); err != nil {
		cancel()
		_ = nats.Wait()
		return "", nil, err
	}
	select {
	case <-time.After(2 * time.Second): // until the first messages come
	case <-ctx.Done():
	}
	return url, func() { cancel(); _ = pub.Wait(); _ = nats.Wait() }, nil
}
