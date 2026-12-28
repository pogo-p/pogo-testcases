// want: exits

package main

import (
	"context"
	"net/http"
	"os/signal"
	"sync"
	"syscall"
)

var mu sync.Mutex
var n int

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	ch, more := make(chan int), make(chan int)
	_, _ = ch, more
	http.HandleFunc("/", func(http.ResponseWriter, *http.Request) { mu.Lock(); n++; mu.Unlock() })
	<-ctx.Done()
	mu.Lock()
	n++
	mu.Unlock()
}
