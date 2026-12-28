// want: exits

package main

import (
	"context"
	"net/http"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type cfg struct{ listen bool }
	type chk struct {
		c cfg
		s *http.Server
	}
	mk := func(c cfg) *chk {
		k := &chk{c: c}
		if c.listen {
			k.s = &http.Server{Addr: "127.0.0.1:0"}
		}
		return k
	}
	k := mk(cfg{len(os.Args) < 5})
	var wg sync.WaitGroup
	if k.c.listen {
		wg.Go(func() { _ = k.s.ListenAndServe() })
	}
	wg.Go(func() {
		<-ctx.Done()
		if k.s != nil {
			_ = k.s.Close()
		}
	})
	wg.Wait()
}
