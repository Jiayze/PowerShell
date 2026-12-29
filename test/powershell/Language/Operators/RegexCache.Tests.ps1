# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

Describe 'Culture of cached regular expressions' -Tags 'CI' {
    It '<Operator> returns the expected result after switching from <First>' -TestCases @(
        foreach ($first in 'tr-TR', 'en-US') {
            @{ Operator = '-match'; First = $first; Run = { param($p) 'I' -match $p }; Turkish = $false; English = $true }
            @{ Operator = '-notmatch'; First = $first; Run = { param($p) 'I' -notmatch $p }; Turkish = $true; English = $false }
            @{ Operator = '-cmatch with inline IgnoreCase'; First = $first; Run = { param($p) 'I' -cmatch "(?i)$p" }; Turkish = $false; English = $true }
            @{ Operator = '-replace'; First = $first; Run = { param($p) 'I' -replace $p, 'X' }; Turkish = 'I'; English = 'X' }
            @{ Operator = '-split'; First = $first; Run = { param($p) ('aIb' -split $p) -join ',' }; Turkish = 'aIb'; English = 'a,b' }
            @{ Operator = 'switch -regex'; First = $first; Run = { param($p) switch -regex ('I') { $p { $true } default { $false } } }; Turkish = $false; English = $true }
            @{ Operator = '-split with CultureInvariant'; First = $first; Run = { param($p) ('aIb' -split $p, 0, 'CultureInvariant') -join ',' }; Turkish = 'a,b'; English = 'a,b' }
        }
    ) {
        param($Operator, $First, $Run, $Turkish, $English)

        # Each operator and priming order gets a distinct pattern with the same match.
        $pattern = "i(?#$Operator-$First)"
        $second = if ($First -eq 'tr-TR') { 'en-US' } else { 'tr-TR' }
        $original = [cultureinfo]::CurrentCulture
        try {
            foreach ($culture in $First, $second) {
                [cultureinfo]::CurrentCulture = $culture
                $expected = if ($culture -eq 'tr-TR') { $Turkish } else { $English }
                (& $Run $pattern) | Should -BeExactly $expected
            }
        }
        finally {
            [cultureinfo]::CurrentCulture = $original
        }
    }

    It 'Matches the same pattern in parallel runspaces using their own cultures' {
        $results = 'tr-TR', 'en-US' | ForEach-Object -Parallel {
            [cultureinfo]::CurrentCulture = $_
            "$_=$('I' -match 'i(?#runspace)')"
        } -UseNewRunspace

        ($results | Sort-Object) -join ',' | Should -BeExactly 'en-US=True,tr-TR=False'
    }
}

Describe 'Culture changes within a regex switch' -Tags 'CI' {
    It 'Reevaluates literal patterns when a clause changes the culture between inputs' {
        $original = [cultureinfo]::CurrentCulture
        try {
            [cultureinfo]::CurrentCulture = 'tr-TR'
            $hits = switch -Regex -CaseSensitive ('I', 'I', 'I') {
                '(?i)i(?#literal)' { [cultureinfo]::CurrentCulture.Name }
                'I' {
                    [cultureinfo]::CurrentCulture = if ([cultureinfo]::CurrentCulture.Name -eq 'tr-TR') { 'en-US' } else { 'tr-TR' }
                }
            }

            @($hits).Count | Should -Be 1
            $hits | Should -BeExactly 'en-US'
        }
        finally {
            [cultureinfo]::CurrentCulture = $original
        }
    }
}
