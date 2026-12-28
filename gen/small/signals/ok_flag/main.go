// want: exits

package main

import (
	"os"
	"os/signal"
	"sync/atomic"
	"syscall"
	"time"
)

func main() {
	c := make(chan os.Signal, 1)
	signal.Notify(c, syscall.SIGTERM)
	var over atomic.Bool
	go func() { <-c; over.Store(true) }()
	for !over.Load() {
		time.Sleep(time.Millisecond)
	}
}
