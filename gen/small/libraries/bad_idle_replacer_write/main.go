// want: hangs

package main

import (
	"context"
	"io"
	"os/signal"
	"strings"
	"syscall"
)

type stuck struct{ c chan int }

func (s stuck) Write(p []byte) (int, error) { s.c <- 1; return len(p), nil }
func dump(w io.Writer) int                  { n, _ := strings.NewReplacer("a", "b").WriteString(w, "abc"); return n }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	s := stuck{make(chan int)}
	<-ctx.Done()
	dump(s)
}
