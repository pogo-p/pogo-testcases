// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

type conn struct{ quit chan int }

func (c *conn) stop() { close(c.quit) }

func main() {
	ctx, end := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer end()
	var wg sync.WaitGroup
	_ = &wg
	c := &conn{make(chan int)}
	m := map[string]*conn{os.Args[0]: c}
	<-ctx.Done()
	for _, c := range m {
		c.stop()
	}
	<-make(chan int)
}
