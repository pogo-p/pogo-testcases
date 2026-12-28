// want: exits

package main

import (
	"context"
	"net/http"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	s := &http.Server{Addr: "127.0.0.1:0"}
	done := make(chan int)
	go func() { defer close(done); <-ctx.Done(); _ = s.Shutdown(context.Background()) }()
	_ = s.ListenAndServe()
	<-done
}
