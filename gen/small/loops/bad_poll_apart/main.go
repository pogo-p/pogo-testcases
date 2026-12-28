// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"sync/atomic"
	"syscall"
	"time"
)

func main() {
	_, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	var w0 sync.WaitGroup
	var mu sync.Mutex
	var up atomic.Bool
	q0 := make(chan int)
	hup, all := make(chan os.Signal, 1), make(chan os.Signal, 1)
	signal.Notify(hup, syscall.SIGHUP)
	signal.Notify(all, syscall.SIGHUP, os.Interrupt, syscall.SIGTERM)
	d0 := make(chan int)
	d1 := make(chan int)
	d3 := make(chan int)
	w0.Add(1)
	go func() {
		defer w0.Done()
		defer close(d0)
		for !up.Load() {
			time.Sleep(time.Millisecond)
		}
	}()
	w0.Add(1)
	go func() {
		defer w0.Done()
		defer close(d1)
		for !up.Load() {
			time.Sleep(time.Millisecond)
		}
	}()
	go func() {
		defer close(d3)
		mu.Lock()
		mu.Unlock()
	}()
	mu.Lock()
	<-d1
	mu.Unlock()
	close(q0)
}
