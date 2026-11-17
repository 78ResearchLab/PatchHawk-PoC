/* GHSA-76c4-7552-ffhv: only public functions from <winpr/collections.h>.
 * case 1: reset, remove head, replace head, advance and read.
 * case 2: remove currently enumerated node, then advance.
 * control: enumerate without mutation. Both exact releases use this caller. */
#include <stdio.h>
#include <string.h>
#include <winpr/collections.h>

static int first = 1;
static int second = 2;

int main(int argc, char **argv)
{
    if (argc != 2)
        return 2;
    wLinkedList *list = LinkedList_New();
    if (!list || !LinkedList_AddLast(list, &first) ||
        !LinkedList_AddLast(list, &second))
        return 3;

    LinkedList_Enumerator_Reset(list);
    if (strcmp(argv[1], "reset-remove") == 0) {
        void *value = LinkedList_First(list);
        LinkedList_RemoveFirst(list);
        if (!LinkedList_AddFirst(list, value))
            return 4;
    } else if (strcmp(argv[1], "remove-current") == 0) {
        if (!LinkedList_Enumerator_MoveNext(list))
            return 5;
        if (!LinkedList_Remove(list, LinkedList_Enumerator_Current(list)))
            return 6;
    } else if (strcmp(argv[1], "control") != 0) {
        return 7;
    }

    while (LinkedList_Enumerator_MoveNext(list)) {
        const int *value = LinkedList_Enumerator_Current(list);
        printf("%d\n", value ? *value : -1);
    }
    LinkedList_Free(list);
    return 0;
}
