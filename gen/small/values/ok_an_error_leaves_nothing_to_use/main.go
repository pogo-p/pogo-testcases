// want: exits

package main

import (
	"context"
	"errors"
	"os"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

type conn struct {
	mu   sync.Mutex
	lost chan int
}

func port() (int, error) {
	if len(os.Args) > 1 {
		return 0, errors.New("no port")
	}
	return 1, nil
}
func dial(ctx context.Context) (*conn, error) {
	_, err := port()
	if err != nil {
		return nil, err
	}
	c := &conn{lost: make(chan int)}
	dctx, cancel := context.WithTimeout(ctx, time.Second)
	defer cancel()
	<-dctx.Done()
	return c, nil
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	c, err := dial(ctx)
	if err != nil {
		return
	}
	c.mu.Lock()
	c.mu.Unlock()
}
