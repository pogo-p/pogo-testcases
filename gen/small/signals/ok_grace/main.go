// want: exits

package main

import (
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	c := make(chan os.Signal, 1)
	signal.Notify(c, syscall.SIGTERM)
	<-c
	done := make(chan int)
	go func() { time.Sleep(time.Hour); close(done) }()
	select {
	case <-done:
	case <-time.After(time.Millisecond):
	}
}
