// want: exits

package main

import (
	"context"
	"net/http"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var wg sync.WaitGroup
	srv := &http.Server{}
	c, cancel := context.WithCancel(context.Background())
	wg.Go(func() { <-c.Done() })
	srv.RegisterOnShutdown(cancel)
	<-ctx.Done()
	t, stopT := context.WithTimeout(context.Background(), time.Second)
	defer stopT()
	_ = srv.Shutdown(t)
	wg.Wait()
}
