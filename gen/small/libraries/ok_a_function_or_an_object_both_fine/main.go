// want: exits

package main

import (
	"context"
	"net/http"
	"os"
	"os/signal"
	"syscall"
)

var ch = make(chan int)

type own interface {
	ServeHTTP(http.ResponseWriter, *http.Request)
}
type good struct{}
type bad struct{}

func (*good) ServeHTTP(http.ResponseWriter, *http.Request) {}
func (*bad) ServeHTTP(http.ResponseWriter, *http.Request)  { close(ch) }
func hang(http.ResponseWriter, *http.Request)              { <-ch }
func fine(http.ResponseWriter, *http.Request)              {}
func closes(http.ResponseWriter, *http.Request)            { close(ch) }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	<-ctx.Done()
	var h http.Handler = &good{}
	if len(os.Args) > 1 {
		h = http.HandlerFunc(fine)
	}
	h.ServeHTTP(nil, nil)
}
