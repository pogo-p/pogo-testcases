// want: hangs

package main

import (
	"context"
	"fmt"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

var few = len(os.Args) < 5

var mu sync.Mutex

type s struct{}

func (s) String() string { mu.Lock(); defer mu.Unlock(); return "" }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	<-ctx.Done()
	mu.Lock()
	fmt.Println(s{})
	mu.Unlock()
}
