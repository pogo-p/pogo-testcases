// want: exits

package main

import (
	"context"
	"net/http"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	srv := &http.Server{}
	go func() { <-ctx.Done(); srv.Close() }()
	_ = srv.ListenAndServe()
}
