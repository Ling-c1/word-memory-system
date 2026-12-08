package com.wordmem.common;

import lombok.Getter;

/**
 * 业务异常：由全局异常处理器统一转成 Result 返回
 */
@Getter
public class BizException extends RuntimeException {

    private final Integer code;

    public BizException(String message) {
        super(message);
        this.code = 500;
    }

    public BizException(Integer code, String message) {
        super(message);
        this.code = code;
    }

    public static BizException of(String message) {
        return new BizException(message);
    }
}
