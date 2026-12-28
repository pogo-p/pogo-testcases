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

	req, _ := http.NewRequestWithContext(ctx, "GET", "http://localhost", nil)
	_, _ = http.DefaultClient.Do(req)
	<-ctx.Done()
}
