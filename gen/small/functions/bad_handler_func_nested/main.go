// want: hangs, rarely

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
	inner := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { select {} })
	outer := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { inner.ServeHTTP(w, r) })
	s := &http.Server{Addr: "127.0.0.1:0", Handler: outer}
	go s.ListenAndServe()
	<-ctx.Done()
	s.Shutdown(context.Background())
}
