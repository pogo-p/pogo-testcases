// want: exits

package main

import (
	"context"
	"net/http"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	srv, d := &http.Server{}, make(chan int)
	shut := func(s *http.Server) {
		c, end := context.WithTimeout(context.Background(), time.Second)
		defer end()
		_ = s.Shutdown(c)
	}
	_, _ = d, shut
	c, cancel := context.WithCancel(context.Background())
	srv.RegisterOnShutdown(cancel)
	go func() { <-c.Done(); close(d) }()
	<-ctx.Done()
	shut(srv)
	<-d
}
