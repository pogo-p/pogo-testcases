// want: exits

package main

import (
	"context"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	c := &http.Client{Timeout: time.Second}
	<-ctx.Done()
	req, _ := http.NewRequestWithContext(context.Background(), "GET", "http://localhost", nil)
	_, _ = c.Do(req)
}
