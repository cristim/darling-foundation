// NSFileVersion: current version, version store, conflict/resolved/discardable flags, replace and remove.
#import <Foundation/Foundation.h>
static int fails, checks;
#define CK(c, ...) do { checks++; if (!(c)) { fails++; printf("FAIL line %d: ", __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)

static NSURL *writeText(NSString *path, NSString *text)
{
    [text writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    return [NSURL fileURLWithPath:path];
}

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    @autoreleasepool {
        NSFileManager *fm = [NSFileManager defaultManager];
        NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"fileversion-%d", getpid()]];
        [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
        NSURL *item = writeText([dir stringByAppendingPathComponent:@"doc.txt"], @"v3");

        NSFileVersion *cur = [NSFileVersion currentVersionOfItemAtURL:item];
        CK(cur && [[cur.URL path] isEqual:[item path]] && cur.modificationDate != nil, "current version");
        CK([cur.localizedName isEqual:@"doc.txt"] && !cur.isConflict && !cur.isResolved && cur.hasLocalContents, "current fields");
        CK([NSFileVersion currentVersionOfItemAtURL:[NSURL fileURLWithPath:@"/nonexistent/x"]] == nil, "no current version of a missing item");
        CK([NSFileVersion otherVersionsOfItemAtURL:item] == nil, "no other versions yet");
        CK([NSFileVersion unresolvedConflictVersionsOfItemAtURL:item] == nil, "no conflicts yet");

        // adding versions
        NSURL *old1 = writeText([dir stringByAppendingPathComponent:@"old1"], @"v1");
        NSError *err = nil;
        NSFileVersion *v1 = [NSFileVersion addVersionOfItemAtURL:item withContentsOfURL:old1 options:0 error:&err];
        CK(v1 && !err, "add by copying");
        CK([fm fileExistsAtPath:[old1 path]], "copy leaves the source");
        CK([[NSString stringWithContentsOfURL:v1.URL encoding:NSUTF8StringEncoding error:NULL] isEqual:@"v1"], "version contents");
        NSURL *old2 = writeText([dir stringByAppendingPathComponent:@"old2"], @"v2");
        NSFileVersion *v2 = [NSFileVersion addVersionOfItemAtURL:item withContentsOfURL:old2 options:NSFileVersionAddingByMoving error:&err];
        CK(v2 && ![fm fileExistsAtPath:[old2 path]], "add by moving removes the source");
        CK([[v1.persistentIdentifier description] length] > 0 && ![v1.persistentIdentifier isEqual:v2.persistentIdentifier], "distinct identifiers");
        CK([[NSFileVersion otherVersionsOfItemAtURL:item] count] == 2, "two other versions");
        NSFileVersion *again = [NSFileVersion versionOfItemAtURL:item forPersistentIdentifier:v1.persistentIdentifier];
        CK(again && [again.URL isEqual:v1.URL], "lookup by identifier");
        CK([NSFileVersion versionOfItemAtURL:item forPersistentIdentifier:@"bogus"] == nil, "unknown identifier");
        CK([NSFileVersion versionOfItemAtURL:item forPersistentIdentifier:@"../x"] == nil, "path-like identifier rejected");
        CK([[NSFileVersion versionOfItemAtURL:item forPersistentIdentifier:@"current"].URL isEqual:cur.URL] || [[[NSFileVersion versionOfItemAtURL:item forPersistentIdentifier:@"current"].URL path] isEqual:[item path]], "current identifier");
        CK(v1.localizedNameOfSavingComputer != nil && v1.modificationDate != nil, "version fields");
        NSFileVersion *missing = [NSFileVersion addVersionOfItemAtURL:item withContentsOfURL:[NSURL fileURLWithPath:@"/nonexistent/c"] options:0 error:&err];
        CK(missing == nil && err != nil, "missing contents fails with an error");
        CK([[NSFileVersion otherVersionsOfItemAtURL:item] count] == 2, "failed add leaves no version behind");

        // flags
        CK(!v1.isDiscardable && !v1.isResolved && !v1.isConflict, "initial flags");
        v1.resolved = YES; v1.discardable = YES;
        NSFileVersion *reload = [NSFileVersion versionOfItemAtURL:item forPersistentIdentifier:v1.persistentIdentifier];
        CK(reload.isResolved && reload.isDiscardable, "flags persist");
        BOOL raised = NO;
        @try { v1.resolved = NO; } @catch (NSException *e) { raised = YES; }
        CK(raised, "unresolving raises");
        raised = NO;
        @try { v1.discardable = NO; } @catch (NSException *e) { raised = YES; }
        CK(raised, "undiscardable raises");
        raised = NO;
        @try { cur.discardable = YES; } @catch (NSException *e) { raised = YES; }
        CK(raised, "discardable current version raises");
        raised = NO;
        @try { [cur removeAndReturnError:NULL]; } @catch (NSException *e) { raised = YES; }
        CK(raised, "removing the current version raises");
        raised = NO;
        @try { [cur replaceItemAtURL:item options:0 error:NULL]; } @catch (NSException *e) { raised = YES; }
        CK(raised, "replacing with the current version raises");

        // replace
        NSURL *target = writeText([dir stringByAppendingPathComponent:@"target.txt"], @"target");
        NSURL *result = [v2 replaceItemAtURL:target options:0 error:&err];
        CK(result != nil && [[NSString stringWithContentsOfURL:target encoding:NSUTF8StringEncoding error:NULL] isEqual:@"v2"], "replace copies the version over the item");
        CK([[NSFileVersion otherVersionsOfItemAtURL:item] count] == 2, "replace by copying keeps the version");
        NSURL *fresh = [NSURL fileURLWithPath:[dir stringByAppendingPathComponent:@"promoted.txt"]];
        CK([v2 replaceItemAtURL:fresh options:NSFileVersionReplacingByMoving error:&err] != nil && [fm fileExistsAtPath:[fresh path]], "replace creates a missing item");
        CK([[NSFileVersion otherVersionsOfItemAtURL:item] count] == 1, "replace by moving removes the version");

        // remove
        CK([v1 removeAndReturnError:&err] && [NSFileVersion otherVersionsOfItemAtURL:item] == nil, "remove a version");
        [NSFileVersion addVersionOfItemAtURL:item withContentsOfURL:writeText([dir stringByAppendingPathComponent:@"o3"], @"x") options:0 error:NULL];
        CK([NSFileVersion removeOtherVersionsOfItemAtURL:item error:&err] && [NSFileVersion otherVersionsOfItemAtURL:item] == nil, "remove other versions");
        CK([NSFileVersion removeOtherVersionsOfItemAtURL:item error:&err], "removing with none stored succeeds");

        NSURL *tmp = [NSFileVersion temporaryDirectoryURLForNewVersionOfItemAtURL:item];
        BOOL isDir = NO;
        CK([fm fileExistsAtPath:[tmp path] isDirectory:&isDir] && isDir, "temporary directory exists");
        [fm removeItemAtURL:tmp error:NULL];

        __block BOOL called = NO;
        [NSFileVersion getNonlocalVersionsOfItemAtURL:item completionHandler:^(NSArray *v, NSError *e) { called = (e == nil); }];
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.3]];
        CK(called, "non-local versions completion handler runs");
        [fm removeItemAtPath:dir error:NULL];
    }
    printf("%s: %d checks, %d failures\n", fails ? "FAIL" : "PASS", checks, fails);
    return fails != 0;
}
