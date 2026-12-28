// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"sort"
	"syscall"
)

var few = len(os.Args) < 5

type l []int

func (l) Len() int           { return 2 }
func (l) Swap(i, j int)      {}
func (l) Less(i, j int) bool { return i < j }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	<-ctx.Done()
	sort.Sort(l{1, 2})
}
