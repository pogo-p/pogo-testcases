// want: hangs

// signal-handlers runs a registered function for each signal, instead of cancelling a ctx.
//
// Bug: SIGTERM's function waits for every goroutine, the one it runs on included.
package main

import (
	"log"
	"os"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

type app struct {
	wg   sync.WaitGroup
	quit chan struct{}
	done chan struct{}
}

func main() {
	a := &app{quit: make(chan struct{}), done: make(chan struct{})}
	a.on(syscall.SIGUSR1, func() { log.Print("still here") })
	a.on(syscall.SIGTERM, a.shutdown)
	a.wg.Go(a.work)
	<-a.done
	log.Print("stopped")
}

// on runs f each time sig arrives, until the app quits.
func (a *app) on(sig os.Signal, f func()) {
	c := make(chan os.Signal, 1)
	signal.Notify(c, sig)
	a.wg.Go(func() {
		for {
			select {
			case <-c:
				f()
			case <-a.quit:
				return
			}
		}
	})
}

func (a *app) shutdown() {
	close(a.quit)
	a.wg.Wait()
	close(a.done)
}

func (a *app) work() {
	t := time.NewTicker(100 * time.Millisecond)
	defer t.Stop()
	for {
		select {
		case <-t.C:
		case <-a.quit:
			return
		}
	}
}
