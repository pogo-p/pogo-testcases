// want: hangs, on TERM HUP

// signal-reload serves until SIGTERM and reloads its config on SIGHUP.
//
// Bug: a SIGHUP during shutdown blocks the reloader on a channel main no longer reads, and main waits for the reloader.
package main

import (
	"context"
	"log"
	"os"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

type config struct{ loaded time.Time }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM, syscall.SIGINT)
	defer stop()

	hup := make(chan os.Signal, 1)
	signal.Notify(hup, syscall.SIGHUP)
	reloaded := make(chan config)
	quit := make(chan struct{})

	var wg sync.WaitGroup
	wg.Go(func() {
		for {
			select {
			case <-hup:
				reloaded <- config{loaded: time.Now()}
			case <-quit:
				return
			}
		}
	})

	serve(ctx, reloaded)
	drain()
	close(quit)
	wg.Wait()
	log.Print("stopped")
}

func serve(ctx context.Context, reloaded <-chan config) {
	for {
		select {
		case c := <-reloaded:
			log.Print("serving with the config of ", c.loaded)
		case <-ctx.Done():
			return
		}
	}
}

// drain lets requests in flight finish.
func drain() { time.Sleep(500 * time.Millisecond) }
