// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	ls := map[string]*sync.Mutex{"a": {}, "b": {}}
	var a, b sync.WaitGroup
	go func() { l := ls["a"]; l.Lock(); defer l.Unlock(); println() }()
	a.Go(func() { <-ctx.Done() })
	b.Go(func() { <-ctx.Done(); select {} })
	a.Wait()
	b.Wait()
}
