import { AbstractControl, ValidationErrors, ValidatorFn, Validators } from '@angular/forms';

/** サーバー側（AuthDtos.PASSWORD_PATTERN）と同じルール: 8〜64 文字の半角英数記号で、英字と数字を両方含む */
export const passwordValidators = [
  Validators.required,
  Validators.pattern(/^(?=.*[A-Za-z])(?=.*\d)[\x21-\x7E]{8,64}$/),
];

export const PASSWORD_HINT = '8〜64文字の半角英数記号で、英字と数字を両方含めてください';

/** 2 つの入力欄が同じ値かをチェックする（FormGroup に付ける） */
export function sameValue(first: string, second: string): ValidatorFn {
  return (group: AbstractControl): ValidationErrors | null => {
    const a = group.get(first)?.value;
    const b = group.get(second)?.value;
    return a && b && a !== b ? { mismatch: true } : null;
  };
}
