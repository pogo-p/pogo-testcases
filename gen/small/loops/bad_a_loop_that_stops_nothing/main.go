// want: hangs

package main

import (
	"context"
	"fmt"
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
	q := make(chan int)
	<-ctx.Done()
	for _, x := range os.Args {
		fmt.Print(x)
	}
	<-q
}
